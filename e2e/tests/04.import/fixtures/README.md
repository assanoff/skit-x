Request bodies too big to write in a test (hurl reads a file only from the
directory of the test, so they live here).

- `import-1001-widgets.json` - an import of 1001 widgets, one more than the
  maximum of 1000 in docs/swagger.yaml (ImportWidgetsReq.widgets.maxItems).
  Used by `../03.size-limits.hurl`.
