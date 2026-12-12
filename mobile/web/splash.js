// The flower waits until the app has drawn its first frame.
addEventListener("flutter-first-frame", () => {
  const splash = document.getElementById("splash");
  splash.classList.add("away");
  setTimeout(() => splash.remove(), 500);
});
