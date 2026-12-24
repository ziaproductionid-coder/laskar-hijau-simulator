# Misi Taman Bersih — GitHub Actions Android build

## Build workflow
Workflow file: `.github/workflows/android-apk.yml`

It runs on push to `main` and can also be started manually from the Actions tab.
Expected output artifact: `Misi-Taman-Bersih-Android`.

## Upload project to GitHub (from phone)
1. Create a new **Public** or **Private** repository on GitHub named `misi-taman-bersih`.
2. Upload the contents of this folder to the repository root (not the containing folder).
3. Ensure `.github/workflows/android-apk.yml` is included. GitHub's mobile web upload can hide dot-folders; if so, use GitHub's web editor to create `.github/workflows/android-apk.yml` and paste the workflow content.
4. Open the repository's **Actions** tab and enable Actions if prompted.
5. Select **Build Android APK** → **Run workflow**.
6. When it finishes, open the successful run and download the artifact **Misi-Taman-Bersih-Android**.
7. Extract the downloaded artifact ZIP; install `Misi_Taman_Bersih.apk` on Android.

## Important caveat
This workflow is a starter template, not a verified build. Android export requires the matching Godot export templates and Android SDK/JDK. The container image preinstalls a Godot/Android toolchain, but compatibility can vary; if export fails, inspect the first failing log line and update the image/toolchain or project export preset accordingly. APK is unsigned for release distribution (debug export can be installed for local testing).
