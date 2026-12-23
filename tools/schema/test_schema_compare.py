import tempfile
import unittest
from pathlib import Path

from schema_compare import Inventory, InventoryError, SchemaComparison


class SchemaComparisonTest(unittest.TestCase):
    """The inventories come from `cat fixture`, so no database is involved."""

    def inventory(self, *lines: str) -> Inventory:
        handle = tempfile.NamedTemporaryFile("w", suffix=".txt", delete=False)
        handle.write("\n".join(lines) + "\n")
        handle.close()
        self.addCleanup(Path(handle.name).unlink)
        return Inventory("postgres", ["cat", handle.name])

    def test_identical_schemas_pass(self):
        lines = ["rel|core.player|r", "col|core.player.id|bigint|nn=true"]
        self.assertTrue(SchemaComparison(self.inventory(*lines), self.inventory(*lines)).run().identical)

    def test_a_column_added_by_hand_is_listed(self):
        expected = self.inventory("rel|core.player|r")
        live = self.inventory("rel|core.player|r", "col|core.player.hand_added|integer|nn=false")
        difference = SchemaComparison(expected, live).run()
        self.assertEqual(["col core.player.hand_added"], [str(o) for o in difference.added_on_live])

    def test_a_dropped_object_is_listed(self):
        expected = self.inventory("rel|core.player|r", "idx|core.player_idx|create index")
        live = self.inventory("rel|core.player|r")
        difference = SchemaComparison(expected, live).run()
        self.assertEqual(["idx core.player_idx"], [str(o) for o in difference.missing_on_live])

    def test_an_altered_column_is_reported_with_both_definitions(self):
        expected = self.inventory("col|core.player.id|integer|nn=true")
        live = self.inventory("col|core.player.id|bigint|nn=true")
        report = SchemaComparison(expected, live).run().report()
        self.assertIn("migrations: integer|nn=true", report)
        self.assertIn("live:       bigint|nn=true", report)

    def test_an_empty_inventory_is_an_error_not_an_empty_schema(self):
        with self.assertRaises(InventoryError):
            SchemaComparison(self.inventory("rel|core.player|r"), Inventory("postgres", ["true"])).run()


if __name__ == "__main__":
    unittest.main()
