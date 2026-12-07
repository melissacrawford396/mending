.PHONY: package

pkg:
	flutter build apk --release && rm -f ~/Downloads/app-release.apk && cp build/app/outputs/flutter-apk/app-release.apk ~/Downloads/app-release.apk

and:
	flutter emulators --launch Pixel_8_API_35   # Run the Android emulator