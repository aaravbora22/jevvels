import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

class TradingViewWebView extends StatefulWidget {
  const TradingViewWebView({super.key});

  @override
  State<TradingViewWebView> createState() => _TradingViewWebViewState();
}

class _TradingViewWebViewState extends State<TradingViewWebView> {
  late final WebViewController _controller;
  Brightness? _loaded;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final brightness = Theme.of(context).brightness;
    if (brightness == _loaded) return;
    _loaded = brightness;
    _controller.loadHtmlString(_tradingViewHtml(brightness));
  }

  @override
  Widget build(BuildContext context) {
    return WebViewWidget(controller: _controller);
  }
}

String _tradingViewHtml(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final background = dark ? '#0F0F0F' : '#FFFFFF';
  final grid = dark ? 'rgba(242, 242, 242, 0.06)' : 'rgba(39, 36, 36, 0.08)';

  return '''
<!DOCTYPE html>
<html>
  <head>
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <style>
      html, body {
        margin: 0;
        padding: 0;
        height: 100%;
        width: 100%;
        overflow: hidden;
        background-color: $background;
      }
      #offline { display: none; }
      .offline #offline {
        display: block;
        padding: 40% 24px 0;
        text-align: center;
        font: 16px -apple-system, sans-serif;
        color: ${dark ? '#BBBBBB' : '#555555'};
      }
    </style>
  </head>
  <body>
    <div id="offline">Connect to the internet to see the live chart</div>
    <div class="tradingview-widget-container" style="height:100%;width:100%">
      <div class="tradingview-widget-container__widget" style="height:100%;width:100%"></div>
      <script type="text/javascript" src="https://s3.tradingview.com/external-embedding/embed-widget-advanced-chart.js" async onerror="document.body.className = 'offline'">
      {
        "allow_symbol_change": true,
        "calendar": false,
        "details": false,
        "hide_side_toolbar": true,
        "hide_top_toolbar": false,
        "hide_legend": false,
        "hide_volume": false,
        "hotlist": false,
        "interval": "D",
        "locale": "en",
        "save_image": true,
        "style": "1",
        "symbol": "OANDA:XAUUSD",
        "theme": "${dark ? 'dark' : 'light'}",
        "timezone": "Etc/UTC",
        "backgroundColor": "$background",
        "gridColor": "$grid",
        "watchlist": [],
        "withdateranges": false,
        "compareSymbols": [],
        "studies": [],
        "autosize": true
      }
      </script>
    </div>
  </body>
</html>
''';
}
