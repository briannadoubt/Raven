# UniversalTodo

The iPhone Xcode target builds the same Swift source as the browser target. On iPhone it imports Apple's SwiftUI. On WASI the Raven package supplies that module.

## Build and serve the browser release

Use the standalone Swift.org 6.4.2 toolchain, Node.js 22 with npm, and Python 3. Run these commands from the repository root.

```sh
swift sdk install https://download.swift.org/swift-6.4.2-release/wasm-sdk/swift-6.4.2-RELEASE/swift-6.4.2-RELEASE_wasm.artifactbundle.tar.gz --checksum 83baca83553f8c443cda7b84800912e6e709c3acd2e7ebf277794ca5836c0da5
swift package --package-path Examples/UniversalTodo --swift-sdk swift-6.4.2-RELEASE_wasm js --product App --configuration release --wasi-runtime uwasi --no-optimize
Scripts/package-universal-todo
python3 -m http.server 8788 --directory .raven/universal-todo
```

Open http://localhost:8788/. To deploy, serve the contents of `.raven/universal-todo` from a static HTTPS host with the `application/wasm` MIME type and HTTP compression.

## Develop with hot reload

With the same compiler and SDK, run these commands from the repository root. Open http://localhost:3000/ after the initial build.

```sh
swift build --product raven
.build/debug/raven dev --input Examples/UniversalTodo
```

## Browser checks

With port 8788 free, run the following after building. Playwright serves the static bundle for each run. It exercises text input, programmatic focus, typed navigation, editing, and browser history at desktop and phone widths. The board name is editable in a sheet and persists across reloads through AppStorage. Tasks live in memory for the current session.

```sh
cd Tests/Browser
npm ci
npx playwright install chromium webkit
npm test -- --workers=1
RAVEN_BROWSER_ENGINE=webkit npm test -- --workers=1
```

The native UI test lives in `Tests/iPhone`. Generate the Xcode project with XcodeGen from this example directory and run the UniversalTodo scheme.
