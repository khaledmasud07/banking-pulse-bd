/// Lightweight, zero-dependency ad/tracker/popup blocker for the in-app
/// News Source WebView (`NavigationDelegate` + cosmetic CSS/JS injection).
abstract final class WebViewAdBlocker {
  /// Essential domains that should never be blocked (e.g., Google News
  /// article redirectors before resolving to the publisher URL).
  static const Set<String> _essentialAllowedHosts = {
    'news.google.com',
    'news.url.google.com',
  };

  /// Curated list of ad networks, trackers, and popup domains blocked at the
  /// request navigation layer.
  static const List<String> blockedDomains = [
    'doubleclick.net',
    'googlesyndication.com',
    'googleadservices.com',
    'taboola.com',
    'outbrain.com',
    'adnxs.com',
    'criteo.com',
    'criteo.net',
    'pubmatic.com',
    'rubiconproject.com',
    'popads.net',
    'mgid.com',
    'mgid.io',
    'analytics.google.com',
    'google-analytics.com',
    'googletagmanager.com',
    'adsystem.com',
    'adsafeprotected.com',
    'moatads.com',
    'scorecardresearch.com',
    'quantserve.com',
    'openx.net',
    'casalemedia.com',
    'bidswitch.net',
    'smartadserver.com',
    'sharethrough.com',
    'teads.tv',
    'popcash.net',
    'propellerads.com',
    'adsterra.com',
    'revcontent.com',
    'onesignal.com',
  ];

  /// Host/URL path fragments blocked even across regional TLDs or subpaths.
  static const List<String> blockedSubstrings = [
    'adservice.google',
    'facebook.net/tr',
    'facebook.com/tr',
  ];

  /// Returns `true` if [url] belongs to a known ad, tracker, or popup source
  /// and should be blocked via `NavigationDecision.prevent`.
  ///
  /// Always preserves [articleHost] (and its subdomains) plus essential
  /// redirectors such as `news.google.com`.
  static bool shouldBlockRequest(String url, {String? articleHost}) {
    final trimmed = url.trim();
    if (trimmed.isEmpty) return false;

    final uri = Uri.tryParse(trimmed);
    if (uri == null) return false;

    final scheme = uri.scheme.toLowerCase();
    if (scheme != 'http' && scheme != 'https') {
      return false;
    }

    final host = _normalizeHost(uri.host);
    if (host.isEmpty) return false;

    // Preserve essential redirect domains (e.g., Google News RSS links).
    for (final allowed in _essentialAllowedHosts) {
      if (host == allowed || host.endsWith('.$allowed')) {
        return false;
      }
    }

    // Never block requests going to the publisher's own article domain.
    final normalizedArticleHost =
        articleHost == null ? '' : _normalizeHost(articleHost);
    if (normalizedArticleHost.isNotEmpty &&
        (host == normalizedArticleHost ||
            host.endsWith('.$normalizedArticleHost'))) {
      return false;
    }

    for (final domain in blockedDomains) {
      if (host == domain || host.endsWith('.$domain')) {
        return true;
      }
    }

    final hostAndPath = '$host${uri.path.toLowerCase()}';
    for (final fragment in blockedSubstrings) {
      if (host.contains(fragment) || hostAndPath.contains(fragment)) {
        return true;
      }
    }

    return false;
  }

  static String _normalizeHost(String rawHost) {
    final lower = rawHost.trim().toLowerCase();
    return lower.startsWith('www.') ? lower.substring(4) : lower;
  }

  /// Lightweight CSS + MutationObserver script injected around ~70% load and
  /// on page finish to collapse ad slots, sticky banners, and push popups
  /// cleanly without leaving blank white gaps.
  static const String cosmeticAdBlockScript = r'''
(function() {
  try {
    var SELECTORS = [
      '.adsbygoogle',
      'ins.adsbygoogle',
      '[id*="google_ads"]',
      '[class*="ad-container"]',
      '[class*="ad-banner"]',
      '[id*="taboola"]',
      '[class*="outbrain"]',
      '[class*="sticky-ad"]',
      '[class*="sticky_ad"]',
      '[id*="sticky-ad"]',
      'iframe[src*="ads"]',
      'iframe[src*="doubleclick"]',
      '.onesignal-slidedown-container',
      '[id*="onesignal-bell"]',
      '[class*="newsletter-popup"]',
      '[class*="push-notification"]'
    ];
    var COMBINED = SELECTORS.join(',');

    function injectStyle() {
      if (document.getElementById('bb-adblocker-style')) return;
      var style = document.createElement('style');
      style.id = 'bb-adblocker-style';
      style.type = 'text/css';
      style.textContent = COMBINED + '{' +
        'display:none!important;' +
        'visibility:hidden!important;' +
        'height:0!important;' +
        'min-height:0!important;' +
        'max-height:0!important;' +
        'margin:0!important;' +
        'padding:0!important;' +
        'border:0!important;' +
        'overflow:hidden!important;' +
        'pointer-events:none!important;' +
      '}';
      (document.head || document.documentElement).appendChild(style);
    }

    function hideNode(el) {
      if (!el || el.nodeType !== 1) return;
      el.style.setProperty('display', 'none', 'important');
      el.style.setProperty('visibility', 'hidden', 'important');
      el.style.setProperty('height', '0', 'important');
      el.style.setProperty('min-height', '0', 'important');
      el.style.setProperty('margin', '0', 'important');
      el.style.setProperty('padding', '0', 'important');
    }

    function sweepRoot(root) {
      if (!root || !root.querySelectorAll) return;
      if (root.matches && root.matches(COMBINED)) {
        hideNode(root);
      }
      var nodes = root.querySelectorAll(COMBINED);
      for (var i = 0; i < nodes.length; i++) {
        hideNode(nodes[i]);
      }
    }

    injectStyle();
    sweepRoot(document.documentElement);

    if (!window.__bbAdObserverInstalled && typeof MutationObserver !== 'undefined') {
      window.__bbAdObserverInstalled = true;
      var pendingTimer = null;
      var queuedNodes = [];
      var observer = new MutationObserver(function(mutations) {
        for (var i = 0; i < mutations.length; i++) {
          var added = mutations[i].addedNodes;
          for (var j = 0; j < added.length; j++) {
            if (added[j] && added[j].nodeType === 1) {
              queuedNodes.push(added[j]);
            }
          }
        }
        if (!queuedNodes.length || pendingTimer) return;
        pendingTimer = setTimeout(function() {
          pendingTimer = null;
          injectStyle();
          var batch = queuedNodes.splice(0, queuedNodes.length);
          for (var k = 0; k < batch.length; k++) {
            sweepRoot(batch[k]);
          }
        }, 120);
      });
      var target = document.body || document.documentElement;
      if (target) {
        observer.observe(target, { childList: true, subtree: true });
      }
    }
  } catch (_) {}
})();
''';
}
