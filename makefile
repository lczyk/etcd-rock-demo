
VERSION:=3.5.22
ARCH:=arm64
URL=https://github.com/etcd-io/etcd/releases/download/v$(VERSION)/etcd-v$(VERSION)-linux-$(ARCH).tar.gz
ARCHIVE=etcd-v$(VERSION)-linux-$(ARCH).tar.gz
DIR=etcd-v$(VERSION)-linux-$(ARCH)

ROCK=fe-kumquat-etcd.rock

.PHONY: build clean start stop ps status test download

build: $(ROCK)

$(ROCK): $(DIR)
	rockcraft pack --verbosity=debug
	mv fe-kumquat-etcd*.rock $(ROCK)

clean: stop
	rockcraft clean
	rm -f $(ROCK)
	rm -f etcd.log
	rm -f $(ARCHIVE)

start: $(ROCK) stop
	podman run --rm -it \
	-p 2379:2379 \
	-p 2380:2380 \
	--name etcd-demo \
	oci-archive:$(ROCK) \
	exec etcd \
	--name my-node \
	--initial-cluster-state new \
	--initial-advertise-peer-urls http://127.0.0.1:2380 \
	--initial-cluster my-node=http://127.0.0.1:2380 \
	--listen-peer-urls http://0.0.0.0:2380 \
	--listen-client-urls http://0.0.0.0:2379 \
	--advertise-client-urls http://127.0.0.1:2379 > etcd.log 2>&1 &

ps:
	podman ps

stop:
	podman rm -f etcd-demo || true

status:
	curl -L 127.0.0.1:2379/v3/maintenance/status -X POST -H "Content-Type: application/json" | jq

test: $(ROCK) stop
	bash ./test.sh

# === targets for downloading and extracting etcd ===
# for this example this is done from the upstream release tarball

download: $(DIR)

$(DIR):
	wget -q $(URL)
	tar xzf $(ARCHIVE) && rm -f $(ARCHIVE)

