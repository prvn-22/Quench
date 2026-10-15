.PHONY: app run test icon snapshot clean

app:
	./scripts/build_app.sh

run: app
	open build/Quench.app

test:
	swift test

icon:
	mkdir -p build/icon && swift packaging/make_icon.swift build/icon
	cp build/icon/AppIcon.icns packaging/AppIcon.icns
	cp build/icon/AppIcon-1024.png packaging/AppIcon-1024.png

snapshot:
	swift build && .build/debug/Quench --snapshot build/snap

clean:
	rm -rf .build build
