Firestore setup and deployment
=================================

Steps to enable Firestore API and deploy security rules for the project.

1) Enable Cloud Firestore API (Console)
- Open the following link (replace project selector if needed):
  https://console.developers.google.com/apis/api/firestore.googleapis.com/overview?project=bgi--login
- Click "Enable" and wait a few minutes for the API to become active.

2) (Optional) Enable via gcloud CLI
```bash
gcloud services enable firestore.googleapis.com --project bgi--login
```

3) Install Firebase CLI (if not installed)
```bash
npm install -g firebase-tools
firebase login
```

4) Select your Firebase project in this repo (one-time)
```bash
firebase use --add
# choose project id: bgi--login
```

5) Deploy Firestore rules from repo root
```bash
firebase deploy --only firestore:rules
```

6) Development note
- The provided `firestore.rules` is a starter template for the owner/caretaker model. It should be reviewed and hardened before public release. In particular, the `get()` check used for caretakers' access can be refined for more efficient and safe queries.

If you'd like, I can:
- Add a Firebase CLI `firebase.json` entry for rules deployment.
- Attempt to deploy rules from this environment if you provide CLI credentials.
