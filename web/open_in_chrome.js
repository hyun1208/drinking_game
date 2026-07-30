/**
 * Prefer Google Chrome when the app is opened in another browser / in-app WebView.
 * - Android: Chrome Intent
 * - iOS: googlechromes:// scheme
 * - Desktop / unsupported: show a one-tap banner (browsers cannot force Chrome)
 *
 * Skip: already Chrome, localhost, ?stay=1, or user dismissed the banner.
 */
(function openInChromePreferred() {
  var params = new URLSearchParams(window.location.search);
  if (params.get('stay') === '1') return;
  try {
    if (sessionStorage.getItem('sullae_stay_here') === '1') return;
  } catch (_) {}

  var host = window.location.hostname;
  if (host === 'localhost' || host === '127.0.0.1') return;

  var ua = navigator.userAgent || '';
  var isChrome =
    /CriOS/i.test(ua) ||
    (/Chrome|Chromium/i.test(ua) && !/Edg|OPR|SamsungBrowser|Whale|NAVER|Kakao|FBAN|FBAV|Instagram|Line\//i.test(ua));
  if (isChrome) return;

  var href = window.location.href;
  var url = new URL(href);
  url.searchParams.set('stay', '1');
  var stayUrl = url.toString();
  var pathAndQuery = window.location.pathname + window.location.search + window.location.hash;
  if (pathAndQuery === '') pathAndQuery = '/';

  var isAndroid = /Android/i.test(ua);
  var isIOS = /iPhone|iPad|iPod/i.test(ua);

  if (isAndroid) {
    var intentUrl =
      'intent://' +
      window.location.host +
      pathAndQuery +
      '#Intent;scheme=https;package=com.android.chrome;S.browser_fallback_url=' +
      encodeURIComponent(stayUrl) +
      ';end';
    window.location.replace(intentUrl);
    return;
  }

  if (isIOS) {
    var chromeUrl =
      'googlechromes://' + window.location.host + pathAndQuery;
    // Attempt Chrome; if it fails, page stays put and banner still helps.
    window.location.href = chromeUrl;
    setTimeout(function () {
      showChromeBanner(stayUrl);
    }, 800);
    return;
  }

  showChromeBanner(stayUrl);

  function showChromeBanner(fallbackStayUrl) {
    if (document.getElementById('chrome-prefer-banner')) return;
    var bar = document.createElement('div');
    bar.id = 'chrome-prefer-banner';
    bar.setAttribute('role', 'dialog');
    bar.setAttribute('aria-label', 'Chrome에서 열기');
    bar.style.cssText =
      'position:fixed;z-index:99999;left:12px;right:12px;bottom:12px;' +
      'padding:14px 16px;border-radius:12px;background:#262016;color:#FFF7E8;' +
      'font-family:system-ui,-apple-system,sans-serif;font-size:14px;line-height:1.45;' +
      'box-shadow:0 8px 24px rgba(0,0,0,.28);display:flex;flex-direction:column;gap:10px;';
    bar.innerHTML =
      '<div><strong style="color:#D9573F">Chrome에서 열어 주세요</strong><br>' +
      'Google 로그인과 게임이 가장 잘 동작합니다.</div>' +
      '<div style="display:flex;gap:8px;flex-wrap:wrap">' +
      '<a id="chrome-prefer-open" href="' +
      href.replace(/"/g, '&quot;') +
      '" style="flex:1;min-width:120px;text-align:center;padding:10px 12px;' +
      'border-radius:10px;background:#D9573F;color:#FFF7E8;text-decoration:none;font-weight:700">' +
      'Chrome으로 열기 안내</a>' +
      '<button id="chrome-prefer-stay" type="button" style="flex:1;min-width:120px;padding:10px 12px;' +
      'border-radius:10px;border:2px solid #1F6075;background:transparent;color:#FFF7E8;font-weight:700">' +
      '이 브라우저에서 계속</button></div>' +
      '<div style="font-size:12px;opacity:.8">주소창에 주소를 복사해 Chrome에 붙여 넣어도 됩니다.</div>';
    document.addEventListener('DOMContentLoaded', function () {
      document.body.appendChild(bar);
      wireBanner(bar, fallbackStayUrl);
    });
    if (document.body) {
      document.body.appendChild(bar);
      wireBanner(bar, fallbackStayUrl);
    }
  }

  function wireBanner(bar, fallbackStayUrl) {
    var stayBtn = document.getElementById('chrome-prefer-stay');
    var openBtn = document.getElementById('chrome-prefer-open');
    if (stayBtn) {
      stayBtn.onclick = function () {
        try {
          sessionStorage.setItem('sullae_stay_here', '1');
        } catch (_) {}
        bar.remove();
        if (window.location.search.indexOf('stay=1') === -1) {
          window.history.replaceState(null, '', fallbackStayUrl);
        }
      };
    }
    if (openBtn) {
      openBtn.onclick = function (e) {
        e.preventDefault();
        var text = window.location.origin + window.location.pathname + window.location.search + window.location.hash;
        if (navigator.clipboard && navigator.clipboard.writeText) {
          navigator.clipboard.writeText(text).then(function () {
            openBtn.textContent = '주소 복사됨 · Chrome에 붙여넣기';
          }).catch(function () {
            prompt('이 주소를 Chrome에 붙여 넣으세요', text);
          });
        } else {
          prompt('이 주소를 Chrome에 붙여 넣으세요', text);
        }
      };
    }
  }
})();
