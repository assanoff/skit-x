#!/usr/bin/env bash
# Widget gRPC CRUD via grpcurl using SERVER REFLECTION (no local .proto needed —
# the server exposes its descriptors because GRPC_REFLECTION=true). Mirrors the
# REST hurl scenario so the gRPC transport + bootstrap are exercised under the
# coverage-instrumented binary.
#
# GRPC_ADDR is the address of gRPC (9090) of the stand on this machine, as
# stend ps shows it: GRPC_ADDR=127.0.0.1:<port> bash e2e/grpc/01.widget.sh
set -euo pipefail

ADDR="${GRPC_ADDR:-localhost:9090}"
SVC="widget.v1.WidgetService"
g() { grpcurl -plaintext "$@"; }

echo "[grpc] reflection: $SVC is advertised"
g "$ADDR" list | grep -qx "$SVC" || { echo "service $SVC not found via reflection"; g "$ADDR" list; exit 1; }

echo "[grpc] CreateWidget"
created=$(g -d '{"name":"grpc-alpha","description":"via grpc"}' "$ADDR" "$SVC/CreateWidget")
id=$(jq -r '.widget.id' <<<"$created")
[ -n "$id" ] && [ "$id" != "null" ] || { echo "no id in create response: $created"; exit 1; }
jq -e '.widget.name == "grpc-alpha"' <<<"$created" >/dev/null

echo "[grpc] GetWidget $id"
g -d "{\"id\":\"$id\"}" "$ADDR" "$SVC/GetWidget" | jq -e --arg id "$id" '.widget.id == $id' >/dev/null

echo "[grpc] ListWidgets contains $id"
g -d '{}' "$ADDR" "$SVC/ListWidgets" | jq -e --arg id "$id" '[.widgets[].id] | index($id) != null' >/dev/null

echo "[grpc] UpdateWidget (partial)"
g -d "{\"id\":\"$id\",\"name\":\"grpc-beta\"}" "$ADDR" "$SVC/UpdateWidget" \
	| jq -e '.widget.name == "grpc-beta" and .widget.description == "via grpc"' >/dev/null

echo "[grpc] DeleteWidget"
g -d "{\"id\":\"$id\"}" "$ADDR" "$SVC/DeleteWidget" >/dev/null

echo "[grpc] GetWidget after delete -> NotFound"
if g -d "{\"id\":\"$id\"}" "$ADDR" "$SVC/GetWidget" 2>/tmp/grpc-err; then
	echo "expected NotFound after delete, got success"; exit 1
fi
grep -qi "NotFound" /tmp/grpc-err || { echo "expected NotFound, got:"; cat /tmp/grpc-err; exit 1; }

echo "[grpc] OK: $SVC CRUD via reflection"
