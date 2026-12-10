import Foundation

/// The script every web wallpaper gets before its own code runs.
///
/// It gives the page the calls Lively wallpapers expect (`livelyPropertyListener`,
/// `livelyWallpaperPlaybackChanged`) and lets Livepaper pause the page, forward the mouse, and
/// read whether the page reacts to audio.
enum LivelyBridge {
    static let script = #"""
    (function () {
      if (window.__livepaper) { return; }

      const nativeFrame = window.requestAnimationFrame.bind(window);
      const state = { paused: false, waiting: [], media: [] };

      // While paused, hold animation frame callbacks instead of running them, which stops
      // canvas and WebGL drawing without the page knowing about Livepaper.
      window.requestAnimationFrame = function (callback) {
        if (state.paused) {
          state.waiting.push(callback);
          return 0;
        }
        return nativeFrame(callback);
      };

      const style = document.createElement('style');
      style.textContent = 'html.livepaper-paused *, html.livepaper-paused *::before, html.livepaper-paused *::after { animation-play-state: paused !important; }';

      function attachStyle() {
        (document.head || document.documentElement).appendChild(style);
      }
      if (document.documentElement) { attachStyle(); } else { document.addEventListener('DOMContentLoaded', attachStyle); }

      function call(name) {
        const args = Array.prototype.slice.call(arguments, 1);
        const fn = window[name];
        if (typeof fn === 'function') {
          try { fn.apply(window, args); } catch (error) { console.error(error); }
        }
      }

      window.__livepaper = {
        setPaused: function (paused) {
          if (state.paused === paused) { return; }
          state.paused = paused;
          document.documentElement.classList.toggle('livepaper-paused', paused);

          if (paused) {
            state.media = Array.from(document.querySelectorAll('video, audio')).filter(function (m) { return !m.paused; });
            state.media.forEach(function (m) { m.pause(); });
          } else {
            state.media.forEach(function (m) { m.play().catch(function () {}); });
            state.media = [];
            const waiting = state.waiting;
            state.waiting = [];
            waiting.forEach(function (callback) { nativeFrame(callback); });
          }
          call('livelyWallpaperPlaybackChanged', JSON.stringify({ IsPaused: paused }));
        },

        property: function (name, value) {
          call('livelyPropertyListener', name, value);
        },

        mouse: function (x, y, type) {
          const target = document.elementFromPoint(x, y) || document.body || document.documentElement;
          const init = { clientX: x, clientY: y, screenX: x, screenY: y, bubbles: true, cancelable: true, view: window };
          target.dispatchEvent(new MouseEvent(type || 'mousemove', init));
          if (window.PointerEvent) {
            const pointerType = type === 'mousedown' ? 'pointerdown' : (type === 'mouseup' ? 'pointerup' : 'pointermove');
            target.dispatchEvent(new PointerEvent(pointerType, Object.assign({ pointerId: 1, pointerType: 'mouse', isPrimary: true }, init)));
          }
        },

        isPaused: function () { return state.paused; }
      };
    })();
    """#
}
