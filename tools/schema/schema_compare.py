#!/usr/bin/env python3
"""Compares the schema a database actually has with the schema the migrations produce.

Both sides run the same inventory query through a command of the caller's choosing (docker exec
against a throwaway database, ssh to the production host, a local psql), so the nightly check,
the migrate gate and a developer's laptop all go through this one implementation.
"""
import argparse
import shlex
import subprocess
import sys
from dataclasses import dataclass
from pathlib import Path

SQL_DIR = Path(__file__).resolve().parent
INVENTORY_SQL = {"postgres": SQL_DIR / "postgres_inventory.sql", "clickhouse": SQL_DIR / "clickhouse_inventory.sql"}


class InventoryError(Exception):
    pass


@dataclass(frozen=True)
class SchemaObject:
    """One catalog object as `kind|identity|definition`."""

    kind: str
    identity: str
    definition: str

    @classmethod
    def parse(cls, line: str) -> "SchemaObject":
        parts = line.split("|", 2)
        if len(parts) != 3:
            raise InventoryError(f"inventory line is not kind|identity|definition: {line!r}")
        return cls(*parts)

    @property
    def key(self) -> tuple[str, str]:
        return (self.kind, self.identity)

    def __str__(self) -> str:
        return f"{self.kind} {self.identity}"


class Inventory:
    """The objects a database holds, read by feeding the inventory query to a command's stdin."""

    def __init__(self, kind: str, command: list[str]):
        self.sql = INVENTORY_SQL[kind].read_text()
        self.command = command

    def read(self) -> dict[tuple[str, str], SchemaObject]:
        done = subprocess.run(self.command, input=self.sql, capture_output=True, text=True)
        if done.returncode != 0:
            raise InventoryError(f"`{shlex.join(self.command)}` exited {done.returncode}: {done.stderr.strip()}")
        objects = [SchemaObject.parse(line) for line in done.stdout.splitlines() if line.strip()]
        if not objects:
            raise InventoryError(f"`{shlex.join(self.command)}` returned no schema objects; wrong database or no access")
        return {obj.key: obj for obj in objects}


@dataclass(frozen=True)
class Difference:
    missing_on_live: list[SchemaObject]
    added_on_live: list[SchemaObject]
    changed: list[tuple[SchemaObject, SchemaObject]]

    @property
    def identical(self) -> bool:
        return not (self.missing_on_live or self.added_on_live or self.changed)

    def report(self) -> str:
        lines = []
        lines += [f"  only on live (added by hand or not in the migrations): {obj}" for obj in self.added_on_live]
        lines += [f"  only in the migrations (missing or dropped on live): {obj}" for obj in self.missing_on_live]
        for expected, live in self.changed:
            lines.append(f"  differs: {expected}")
            lines.append(f"      migrations: {expected.definition}")
            lines.append(f"      live:       {live.definition}")
        return "\n".join(lines)


class SchemaComparison:
    def __init__(self, expected: Inventory, live: Inventory):
        self.expected = expected
        self.live = live

    def run(self) -> Difference:
        expected = self.expected.read()
        live = self.live.read()
        return Difference(
            missing_on_live=[expected[k] for k in sorted(expected.keys() - live.keys())],
            added_on_live=[live[k] for k in sorted(live.keys() - expected.keys())],
            changed=[(expected[k], live[k]) for k in sorted(expected.keys() & live.keys()) if expected[k] != live[k]],
        )


class Cli:
    def run(self, argv: list[str]) -> int:
        parser = argparse.ArgumentParser(description=__doc__)
        sub = parser.add_subparsers(dest="action", required=True)
        check = sub.add_parser("check", help="exit 1 and list the objects when the two databases differ")
        inventory = sub.add_parser("inventory", help="print one database's inventory")
        for p in (check, inventory):
            p.add_argument("kind", choices=sorted(INVENTORY_SQL))
        check.add_argument("--expected-cmd", required=True, help="command that runs SQL from stdin against the database built from the migrations")
        check.add_argument("--live-cmd", required=True, help="command that runs SQL from stdin against the database being checked")
        inventory.add_argument("--cmd", required=True)
        args = parser.parse_args(argv)
        try:
            if args.action == "inventory":
                for key, obj in sorted(Inventory(args.kind, shlex.split(args.cmd)).read().items()):
                    print(f"{obj.kind}|{obj.identity}|{obj.definition}")
                return 0
            difference = SchemaComparison(
                Inventory(args.kind, shlex.split(args.expected_cmd)), Inventory(args.kind, shlex.split(args.live_cmd))
            ).run()
        except InventoryError as error:
            print(f"error: {error}", file=sys.stderr)
            return 2
        if difference.identical:
            print(f"{args.kind}: live schema equals the migrations")
            return 0
        print(f"{args.kind}: live schema differs from the migrations")
        print(difference.report())
        return 1


if __name__ == "__main__":
    sys.exit(Cli().run(sys.argv[1:]))
