{{flutter_js}}
{{flutter_build_config}}

// On a laptop the test shop runs inside a phone-sized frame (see index.html). Everywhere else it fills the page.
_flutter.loader.load({
  config: window.rcPhoneFrame ? { hostElement: document.getElementById('rc-screen') } : {},
});
