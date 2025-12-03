
VERSION:=3.5.22
ARCH:=arm64
URL=https://github.com/etcd-io/etcd/releases/download/v$(VERSION)/etcd-v$(VERSION)-linux-$(ARCH).tar.gz
ARCHIVE=etcd-v$(VERSION)-linux-$(ARCH).tar.gz
DIR=etcd-v$(VERSION)-linux-$(ARCH)

build: $(DIR) clean
	rockcraft pack --verbosity=debug
	mv etcd_*.rock etcd.rock

clean:
	rockcraft clean
	rm -f etcd.rock

podman-run: etcd.rock
	podman run -it --rm oci-archive:etcd.rock

# === targets for downloading and extracting etcd ===
# for this example this is done from the upstream release tarball

clean-all: clean
	rm -rf $(DIR) $(ARCHIVE)

$(ARCHIVE):
	wget $(URL)

$(DIR): $(ARCHIVE)
	tar xzf $(ARCHIVE)

