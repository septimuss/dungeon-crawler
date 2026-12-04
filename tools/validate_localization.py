#!/usr/bin/env python3
"""Localization CSV & Hybrid Dialog JSON validator for Dungeon Crawler (SPEC-07.8 / 07.8.1).

Uses Python 3 standard library only (csv, json, re, pathlib, sys).
Exit code 0 on success, 1 on any validation error.
"""

from __future__ import annotations

import csv
import json
import re
import sys
from pathlib import Path

ROOT_DIR = Path(__file__).resolve().parent.parent
LOCALIZATION_DIR = ROOT_DIR / "data" / "localization"
DIALOGS_DIR = ROOT_DIR / "data" / "dialogs"
MASTER_DIR = ROOT_DIR / "data" / "master"

FILE_PREFIX_RULES: dict[str, tuple[str, ...]] = {
    "monster_strings.csv": ("MONSTER_",),
    "character_strings.csv": ("NPC_", "CHAR_", "CLASS_", "RACE_", "ALIGNMENT_", "GENDER_"),
    "world_strings.csv": ("TOWN_", "DUNGEON_", "EVENT_"),
    "skill_strings.csv": ("SKILL_", "SPELL_", "SCHOOL_"),
    "ui_strings.csv": ("UI_", "COMBAT_", "EVENT_", "ERR_"),
    "dialog_strings.csv": ("DLG_",),
    "item_strings.csv": ("ITEM_",),
}

FORBIDDEN_PREFIXES: tuple[str, ...] = ("NAME_",)

KNOWN_BBCODE_TAGS = {
    "b",
    "i",
    "u",
    "s",
    "code",
    "center",
    "right",
    "left",
    "fill",
    "indent",
    "url",
    "hint",
    "color",
    "bgcolor",
    "fgcolor",
    "outline_size",
    "outline_color",
    "font",
    "font_size",
    "wave",
    "tornado",
    "shake",
    "fade",
    "rainbow",
    "pulse",
}

BBCODE_TOKEN_RE = re.compile(r"\[(\/?)([a-z_]+)(?:=[^\]]*)?\]")
UNITY_TAG_RE = re.compile(r"</?(?:color|size|sprite|b|i)\b[^>]*>", re.IGNORECASE)
NAMED_PLACEHOLDER_RE = re.compile(r"\{([A-Za-z_][A-Za-z0-9_]*)\}")
POSITIONAL_PLACEHOLDER_RE = re.compile(r"\{(\d+)\}")


def check_bbcode_and_unity(text: str, location: str, errors: list[str]) -> None:
    unity_match = UNITY_TAG_RE.search(text)
    if unity_match:
        errors.append(
            f"{location}: Unity legacy tag detected ({unity_match.group(0)!r}); use Godot BBCode instead."
        )

    stack: list[str] = []
    for match in BBCODE_TOKEN_RE.finditer(text):
        is_closing = match.group(1) == "/"
        tag_name = match.group(2)
        if tag_name not in KNOWN_BBCODE_TAGS:
            continue

        if not is_closing:
            stack.append(tag_name)
        else:
            if not stack:
                errors.append(
                    f"{location}: unexpected closing BBCode tag '[/{tag_name}]' with no matching open tag."
                )
            elif stack[-1] != tag_name:
                errors.append(
                    f"{location}: mismatched BBCode closing tag '[/{tag_name}]' (expected '[/{stack[-1]}]')."
                )
                stack.pop()
            else:
                stack.pop()

    for unclosed in stack:
        errors.append(f"{location}: unclosed BBCode tag '[{unclosed}]'.")


def validate_csv_files(errors: list[str]) -> tuple[dict[str, Path], int]:
    all_keys: dict[str, Path] = {}

    if not LOCALIZATION_DIR.exists():
        errors.append(f"{LOCALIZATION_DIR.relative_to(ROOT_DIR).as_posix()}: localization directory not found.")
        return all_keys, 0

    csv_files = sorted(LOCALIZATION_DIR.glob("*.csv"))
    if not csv_files:
        errors.append(f"{LOCALIZATION_DIR.relative_to(ROOT_DIR).as_posix()}: no CSV files found.")
        return all_keys, 0

    expected_locales: list[str] | None = None
    expected_locales_source: str = ""

    for csv_path in csv_files:
        rel_path = csv_path.relative_to(ROOT_DIR).as_posix()
        allowed_prefixes = FILE_PREFIX_RULES.get(csv_path.name)

        with csv_path.open("r", encoding="utf-8", newline="") as f:
            reader = csv.reader(f)
            try:
                header = next(reader)
            except StopIteration:
                errors.append(f"{rel_path}: CSV file is empty.")
                continue

            if len(header) < 2 or header[0].strip() != "keys":
                errors.append(
                    f"{rel_path}: header must start with 'keys' followed by at least one locale column (got {header!r})."
                )
                continue

            locales = [col.strip() for col in header[1:]]
            if any(not loc for loc in locales):
                errors.append(f"{rel_path}: empty locale column name in header {header!r}.")
                continue

            if expected_locales is None:
                expected_locales = locales
                expected_locales_source = rel_path
            elif locales != expected_locales:
                errors.append(
                    f"{rel_path}: locale columns {locales} do not match {expected_locales_source} ({expected_locales})."
                )

            expected_cols = len(header)
            seen_in_file: dict[str, int] = {}

            for row_idx, row in enumerate(reader, start=2):
                if not row or all(cell.strip() == "" for cell in row):
                    continue

                if len(row) != expected_cols:
                    errors.append(
                        f"{rel_path} row {row_idx}: expected {expected_cols} columns, got {len(row)}."
                    )
                    continue

                key = row[0].strip()
                if not key:
                    errors.append(f"{rel_path} row {row_idx}: empty key.")
                    continue

                # 폐기된 접두사 금지 검사
                for forbidden in FORBIDDEN_PREFIXES:
                    if key.startswith(forbidden):
                        errors.append(
                            f"{rel_path} row {row_idx} ({key}): forbidden deprecated prefix '{forbidden}'."
                        )

                # 파일별 허용 접두사 소유권 검사
                if allowed_prefixes is not None and not key.startswith(allowed_prefixes):
                    errors.append(
                        f"{rel_path} row {row_idx} ({key}): key prefix not allowed in {csv_path.name} "
                        f"(allowed: {', '.join(allowed_prefixes)})."
                    )

                if key in seen_in_file:
                    errors.append(
                        f"{rel_path} row {row_idx} ({key}): duplicate key in same file (first seen at row {seen_in_file[key]})."
                    )
                else:
                    seen_in_file[key] = row_idx

                if key in all_keys and all_keys[key] != csv_path:
                    other_rel = all_keys[key].relative_to(ROOT_DIR).as_posix()
                    errors.append(
                        f"{rel_path} row {row_idx} ({key}): duplicate key already defined in {other_rel}."
                    )
                else:
                    all_keys[key] = csv_path

                placeholder_sets: dict[str, set[str]] = {}
                for locale, cell in zip(locales, row[1:]):
                    loc_label = f"{rel_path} row {row_idx} ({key}) [{locale}]"
                    if cell.strip() == "":
                        errors.append(f"{loc_label}: missing translation.")
                        continue

                    check_bbcode_and_unity(cell, loc_label, errors)

                    pos_match = POSITIONAL_PLACEHOLDER_RE.search(cell)
                    if pos_match:
                        errors.append(
                            f"{loc_label}: positional placeholder '{pos_match.group(0)}' is forbidden; use named placeholders."
                        )

                    placeholder_sets[locale] = set(NAMED_PLACEHOLDER_RE.findall(cell))

                if len(placeholder_sets) >= 2:
                    base_locale = locales[0]
                    if base_locale in placeholder_sets:
                        base_set = placeholder_sets[base_locale]
                        for locale, ph_set in placeholder_sets.items():
                            if ph_set != base_set:
                                errors.append(
                                    f"{rel_path} row {row_idx} ({key}): placeholder mismatch between "
                                    f"{base_locale}={sorted(base_set)} and {locale}={sorted(ph_set)}."
                                )

    return all_keys, len(csv_files)


def validate_dialog_files(all_keys: dict[str, Path], errors: list[str]) -> int:
    if not DIALOGS_DIR.exists():
        errors.append(f"{DIALOGS_DIR.relative_to(ROOT_DIR).as_posix()}: dialogs directory not found.")
        return 0

    dialog_files = sorted(DIALOGS_DIR.glob("*.json"))
    for json_path in dialog_files:
        rel_path = json_path.relative_to(ROOT_DIR).as_posix()
        try:
            with json_path.open("r", encoding="utf-8") as f:
                doc = json.load(f)
        except json.JSONDecodeError as exc:
            errors.append(f"{rel_path}: JSON parse error: {exc}")
            continue

        if not isinstance(doc, dict):
            errors.append(f"{rel_path}: root JSON value must be an object.")
            continue

        nodes = doc.get("nodes")
        if not isinstance(nodes, dict) or not nodes:
            errors.append(f"{rel_path}: missing or empty 'nodes' object.")
            continue

        for node_id, node in nodes.items():
            node_loc = f"{rel_path} node '{node_id}'"
            if not isinstance(node, dict):
                errors.append(f"{node_loc}: node must be an object.")
                continue

            text_key = node.get("text_key")
            if not isinstance(text_key, str) or not text_key.strip():
                errors.append(f"{node_loc}: missing required 'text_key'.")
            elif text_key not in all_keys:
                errors.append(f"{node_loc}: text_key '{text_key}' not found in localization CSVs.")

            speaker_name_key = node.get("speaker_name_key", "")
            if isinstance(speaker_name_key, str) and speaker_name_key.strip():
                if speaker_name_key not in all_keys:
                    errors.append(
                        f"{node_loc}: speaker_name_key '{speaker_name_key}' not found in localization CSVs."
                    )

            choices = node.get("choices")
            if choices is not None:
                if not isinstance(choices, list):
                    errors.append(f"{node_loc}: 'choices' must be an array.")
                else:
                    for idx, choice in enumerate(choices):
                        c_loc = f"{node_loc} choice[{idx}]"
                        if not isinstance(choice, dict):
                            errors.append(f"{c_loc}: choice must be an object.")
                            continue
                        c_key = choice.get("text_key")
                        if not isinstance(c_key, str) or not c_key.strip():
                            errors.append(f"{c_loc}: missing required 'text_key'.")
                        elif c_key not in all_keys:
                            errors.append(
                                f"{c_loc}: text_key '{c_key}' not found in localization CSVs."
                            )
                        c_next = choice.get("next")
                        if c_next is not None and c_next != "":
                            if not isinstance(c_next, str) or c_next not in nodes:
                                errors.append(
                                    f"{c_loc}: next node '{c_next}' does not exist in 'nodes'."
                                )

            next_node = node.get("next")
            if next_node is not None and next_node != "":
                if not isinstance(next_node, str) or next_node not in nodes:
                    errors.append(
                        f"{node_loc}: next node '{next_node}' does not exist in 'nodes'."
                    )

    return len(dialog_files)


def validate_master_files(all_keys: dict[str, Path], errors: list[str]) -> int:
    if not MASTER_DIR.exists():
        return 0

    master_files = sorted(MASTER_DIR.glob("*.json"))
    key_fields = ("name_key", "desc_key", "short_key", "unidentified_name_key")

    for json_path in master_files:
        rel_path = json_path.relative_to(ROOT_DIR).as_posix()
        try:
            with json_path.open("r", encoding="utf-8") as f:
                doc = json.load(f)
        except json.JSONDecodeError as exc:
            errors.append(f"{rel_path}: JSON parse error: {exc}")
            continue

        if not isinstance(doc, dict):
            continue

        items = doc.get("items")
        if not isinstance(items, list):
            continue

        for idx, item in enumerate(items):
            if not isinstance(item, dict):
                continue
            item_id = item.get("id", f"index_{idx}")
            for field in key_fields:
                val = item.get(field)
                if isinstance(val, str) and val.strip():
                    if val not in all_keys:
                        errors.append(
                            f"{rel_path} item '{item_id}': {field} '{val}' not found in localization CSVs."
                        )

    return len(master_files)


def main() -> int:
    errors: list[str] = []
    all_keys, csv_count = validate_csv_files(errors)
    dialog_count = validate_dialog_files(all_keys, errors)
    master_count = validate_master_files(all_keys, errors)

    if errors:
        print(f"FAILED: Found {len(errors)} localization error(s):", file=sys.stderr)
        for err in errors:
            print(f"  - {err}", file=sys.stderr)
        return 1

    print(
        f"OK: Checked {len(all_keys)} string keys across {csv_count} CSV files, "
        f"{dialog_count} dialog files, and {master_count} master files."
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
