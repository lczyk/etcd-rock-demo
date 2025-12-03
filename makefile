
VERSION:=3.5.22
ARCH:=arm64
URL=https://github.com/etcd-io/etcd/releases/download/v$(VERSION)/etcd-v$(VERSION)-linux-$(ARCH).tar.gz
ARCHIVE=etcd-v$(VERSION)-linux-$(ARCH).tar.gz
DIR=etcd-v$(VERSION)-linux-$(ARCH)

ROCK=fe-kumquat-etcd.rock

build: $(DIR) clean
	rockcraft pack --verbosity=debug
	mv fe-kumquat-etcd*.rock $(ROCK)

clean:
	rockcraft clean
	rm -f $(ROCK)

podman-run: $(ROCK)
	podman run -it --rm oci-archive:$(ROCK)

# === targets for downloading and extracting etcd ===
# for this example this is done from the upstream release tarball

$(DIR):
	wget $(URL)
	tar xzf $(ARCHIVE)

