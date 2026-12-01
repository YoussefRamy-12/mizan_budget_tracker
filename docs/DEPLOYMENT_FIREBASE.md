# Deploy Mizan to Firebase Hosting

Mizan is a Flutter Web app that stores its budget data in the current browser profile using `shared_preferences`. Firebase Hosting serves the static web build; it does not migrate or sync local browser data.

## One-time setup

1. Install the Firebase CLI: `npm install -g firebase-tools`.
2. Sign in: `firebase login`.
3. From the repository root, list the Firebase projects you can access: `firebase projects:list`.
4. Associate this local repository with the Firebase project created for Mizan:

   ```bash
   firebase use --add
   ```

   Select the Mizan Firebase project and choose or enter a local alias (for example, `default`). This creates `.firebaserc`, which should remain local unless you intentionally want to share the project alias with collaborators. Do not commit credentials or service-account keys.

The repository's `firebase.json` is already configured to publish `build/web` and rewrite client-side routes to `/index.html`. Firebase Hosting serves Mizan from the domain root, so the correct Flutter base href is `/`.

## Build and deploy

Run these commands from the project root:

```bash
flutter pub get
flutter build web --release --base-href /
firebase deploy --only hosting
```

The release files are generated in `build/web/`. The deploy command publishes only the Hosting target; it does not deploy Firebase Functions, Firestore rules, or other Firebase products.

For a preview channel before production:

```bash
firebase hosting:channel:deploy preview
```

Then deploy to the live Hosting site with `firebase deploy --only hosting`.

## Avoiding stale builds after deployment

The Hosting configuration applies revalidation headers to `index.html`, `manifest.json`, Flutter's bootstrap and service-worker entry points (when generated), `version.json`, and `main.dart.js`. Browsers and Firebase's CDN must revalidate these entry-point files instead of indefinitely reusing an old app shell. Static assets and icons use a one-hour cache lifetime; they are not marked immutable because Flutter asset paths can remain stable between builds.

After each release:

1. Build from the current source using the command above (do not deploy an old `build/web` directory).
2. Deploy with `firebase deploy --only hosting`; Firebase Hosting publishes a new release atomically.
3. Open the site with a hard refresh if a browser tab was already open. If the app was installed, close and reopen it after the next online launch so the browser can revalidate the app shell.
4. If a client still shows an older build, clear that site's cached files/service-worker data once, then reload. Do not ask users to clear all browser data: that can erase Mizan's local financial records.

The CI workflow validates pull requests and pushes to `main`; it does not deploy automatically. Production deployment remains an explicit CLI action.
