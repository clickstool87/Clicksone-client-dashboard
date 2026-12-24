{{flutter_js}}
{{flutter_build_config}}

// Keep local development previews self-contained. The standard loader falls
// back to Google's CDN for CanvasKit unless a local base URL is supplied.
// Production hosts keep Flutter's normal CDN behavior.
const isLocalPreview =
  window.location.hostname === 'localhost' ||
  window.location.hostname === '127.0.0.1';
_flutter.loader.load({
  config: {
    canvasKitBaseUrl: isLocalPreview ? 'canvaskit/' : undefined,
  },
});
