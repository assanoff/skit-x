# =============================================================================
# smoke: the service is up and answers
#
# skit-x serves Kubernetes-style probes: /healthz (liveness, "the process is
# alive") and /readyz (readiness, pings the dependencies). There is no generic
# /health, and renaming a route for the sake of uniformity makes no sense: the
# suite checks what the service really serves.
#
# The probes live on the separate technical server of skit-x (DEBUG_ADDR,
# published as {{debug_host}} in the stand), not on the API port {{host}}.
#
# The substantive check is /readyz: it goes to PostgreSQL, so "ok" means "alive
# and with its dependencies". /healthz is checked separately to tell "the
# process is up but the database is down" from "not up at all".
# =============================================================================

# -----------------------------------------------------------------------------
# Step 1: liveness.
# -----------------------------------------------------------------------------
GET http://{{debug_host}}/healthz
HTTP 200
[Asserts]
header "Content-Type" contains "application/json"
jsonpath "$.status" == "ok"

# -----------------------------------------------------------------------------
# Step 2: readiness - the aggregate and the database check itself.
# -----------------------------------------------------------------------------
GET http://{{debug_host}}/readyz
HTTP 200
[Asserts]
header "Content-Type" contains "application/json"
jsonpath "$.status" == "ok"
jsonpath "$.checks.postgres" == "ok"

# -----------------------------------------------------------------------------
# Step 3: an unknown path. Tells "our router answers" from "anything answers":
# without it step 1 could pass on a foreign process listening on the same port.
# -----------------------------------------------------------------------------
GET http://{{host}}/definitely-not-a-route
HTTP 404
