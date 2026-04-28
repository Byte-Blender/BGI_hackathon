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

