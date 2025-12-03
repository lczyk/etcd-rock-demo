#!/usr/bin/env bash
#spellchecker: ignore etcdctl

set -eu

RED='\e[31m'; GREEN='\e[32m'; YELLOW='\e[33m'; BLUE='\e[34m'; NC='\e[0m'

CONTAINER_NAME="fe-kumquat-etcd-test"
ROCK_IMAGE="oci-archive:fe-kumquat-etcd.rock"
CLIENT_URL="http://127.0.0.1:2379"
PEER_URL="http://127.0.0.1:2380"
TIMEOUT=30

_test::info() { echo -e "${BLUE}[INFO]${NC} $1" >&2; }
_test::pass() { echo -e "${GREEN}[PASS]${NC} $1" >&2; }
_test::fail() { echo -e "${RED}[FAIL]${NC} $1" >&2; exit 1; }

_test::cleanup() {
    _test::info "Cleaning up..."
    if podman ps -a --format "{{.Names}}" | grep -q "^${CONTAINER_NAME}$"; then
        podman stop "${CONTAINER_NAME}" &>/dev/null || true
        podman rm "${CONTAINER_NAME}" &>/dev/null || true
    fi
    _test::info "Cleanup complete"
}

trap _test::cleanup EXIT INT TERM

_test::wait_for_etcd() {
    _test::info "Waiting for etcd to be ready (timeout: ${TIMEOUT}s)..."
    local count=0
    while [ $count -lt $TIMEOUT ]; do
        if podman exec "${CONTAINER_NAME}" etcdctl --endpoints="${CLIENT_URL}" endpoint health &>/dev/null; then
            _test::pass "etcd is ready"
            return 0
        fi
        sleep 1
        count=$((count + 1))
    done
    _test::fail "etcd failed to become ready within ${TIMEOUT} seconds"
}

_test::main() {
    command -v podman &>/dev/null || _test::fail "podman is not installed"

    _test::cleanup

    # Test 1: Start etcd container
    _test::info "Starting etcd container: ${CONTAINER_NAME}"
    podman run -d \
        --name "${CONTAINER_NAME}" \
        -p 2379:2379 \
        -p 2380:2380 \
        "${ROCK_IMAGE}" \
        exec etcd \
        --name my-node \
        --initial-cluster-state new \
        --initial-advertise-peer-urls "${PEER_URL}" \
        --initial-cluster "my-node=${PEER_URL}" \
        --listen-peer-urls http://0.0.0.0:2380 \
        --listen-client-urls http://0.0.0.0:2379 \
        --advertise-client-urls "${CLIENT_URL}"
    
    if [ $? -eq 0 ]; then
        _test::pass "Container started successfully"
    else
        _test::fail "Failed to start container"
    fi

    # Wait for etcd to be ready
    _test::wait_for_etcd

    # Check endpoint health
    _test::info "Checking endpoint health"
    HEALTH_OUTPUT=$(podman exec "${CONTAINER_NAME}" etcdctl --endpoints="${CLIENT_URL}" endpoint health 2>&1)
    echo "$HEALTH_OUTPUT" | grep -q "is healthy" || _test::fail "Endpoint health check failed: $HEALTH_OUTPUT"

    # Set a value
    _test::info "Putting key-value pair (foo=bar)"
    podman exec "${CONTAINER_NAME}" etcdctl --endpoints="${CLIENT_URL}" put foo bar
    [ $? -eq 0 ] || _test::fail "Failed to put key-value pair"

    # Get the value
    _test::info "Getting value for key 'foo'"
    VALUE=$(podman exec "${CONTAINER_NAME}" etcdctl --endpoints="${CLIENT_URL}" get foo --print-value-only)
    [ "$VALUE" == "bar" ] || _test::fail "Retrieved incorrect value. Expected 'bar', got '$VALUE'"

    # Delete a key
    _test::info "Deleting key 'foo'"
    podman exec "${CONTAINER_NAME}" etcdctl --endpoints="${CLIENT_URL}" del foo
    [ $? -eq 0 ] || _test::fail "Failed to delete key 'foo'"

    # HTTP API health check (if curl and jq are available)
    if command -v curl &>/dev/null && command -v jq &>/dev/null; then
        _test::info "Testing HTTP API health check"
        HTTP_RESPONSE=$(curl -s -L "${CLIENT_URL}/v3/maintenance/status" \
            -X POST \
            -H "Content-Type: application/json" \
            -d '{}')
        
        if echo "$HTTP_RESPONSE" | jq -e '.version' &>/dev/null; then
            VERSION=$(echo "$HTTP_RESPONSE" | jq -r '.version')
            _test::pass "HTTP API health check passed (version: $VERSION)"
        else
            _test::fail "HTTP API health check failed: $HTTP_RESPONSE"
        fi
    else
        echo -e "${YELLOW}[SKIP]${NC} HTTP API test (curl or jq not available)"
    fi


    # Test 10: Verify key is deleted
    _test::info "Verifying key 'foo' is deleted"
    DELETED_VALUE=$(podman exec "${CONTAINER_NAME}" etcdctl --endpoints="${CLIENT_URL}" get foo --print-value-only 2>&1)
    [ -z "$DELETED_VALUE" ] || _test::fail "Key still exists with value: $DELETED_VALUE"

    _test::pass "ALL TESTS PASSED!"
}

# Run main function
_test::main
