import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// Displays Privacy Policy / Support pages inside a WebView.
///
/// The pages must ALWAYS be reachable, regardless of connectivity, so an
/// offline HTML fallback (black text on a white background) is loaded whenever
/// the remote page cannot be fetched.
class WebViewScreen extends StatefulWidget {
  const WebViewScreen({
    super.key,
    required this.title,
    required this.url,
    required this.kind,
  });

  final String title;
  final String url;

  /// Either 'privacy' or 'support' — selects the offline fallback content.
  final String kind;

  @override
  State<WebViewScreen> createState() => _WebViewScreenState();
}

class _WebViewScreenState extends State<WebViewScreen> {
  late final WebViewController _controller;
  bool _loading = true;
  bool _showedFallback = false;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.white)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (_) {
            if (mounted) setState(() => _loading = false);
          },
          onWebResourceError: (WebResourceError error) {
            // No internet or the host is unreachable -> show local fallback so
            // the policy/support content is always visible.
            if (error.isForMainFrame ?? true) {
              _loadFallback();
            }
          },
          onHttpError: (HttpResponseError error) => _loadFallback(),
        ),
      )
      ..loadRequest(Uri.parse(widget.url));
  }

  void _loadFallback() {
    if (_showedFallback) return;
    _showedFallback = true;
    _controller.loadHtmlString(
      widget.kind == 'support' ? _supportHtml : _privacyHtml,
    );
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text(
          widget.title,
          style: const TextStyle(color: Colors.black, fontWeight: FontWeight.w700),
        ),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 1,
        iconTheme: const IconThemeData(color: Colors.black),
      ),
      body: Stack(
        children: <Widget>[
          WebViewWidget(controller: _controller),
          if (_loading)
            const Center(
              child: CircularProgressIndicator(color: Color(0xFFF6870F)),
            ),
        ],
      ),
    );
  }
}

const String _htmlHead = '''
<meta name="viewport" content="width=device-width, initial-scale=1.0">
<style>
  body { background:#ffffff; color:#000000; font-family:-apple-system,Roboto,Arial,sans-serif;
         margin:0; padding:20px; line-height:1.55; font-size:16px; }
  h1 { font-size:24px; margin:0 0 12px; color:#000000; }
  h2 { font-size:18px; margin:22px 0 8px; color:#000000; }
  p, li { color:#000000; }
  a { color:#0645ad; word-break:break-all; }
  .muted { color:#333333; font-size:14px; }
</style>
''';

const String _privacyHtml = '''
<!DOCTYPE html><html lang="en"><head>$_htmlHead<title>Privacy Policy</title></head>
<body>
<h1>Privacy Policy</h1>
<p class="muted"><strong>Effective Date:</strong> June 2026</p>
<p>Developer ("we", "us", or "our") operates the <strong>Straw Run</strong> mobile
application ("Service"). This Privacy Policy explains how information is collected,
used, and protected when you use the Service.</p>

<h2>Information We Collect</h2>
<p>The Service may collect limited technical information necessary for operation and
improvement of the application, including:</p>
<ul>
  <li>Device type and model</li>
  <li>Operating system version</li>
  <li>Anonymous usage statistics</li>
  <li>Diagnostic and crash information</li>
  <li>IP address (when required for security and analytics purposes)</li>
</ul>
<p>We do not intentionally collect sensitive personal information such as financial
account details, government-issued identification numbers, or biometric data.</p>

<h2>How We Use Information</h2>
<ul>
  <li>Provide and maintain the Service</li>
  <li>Improve app functionality and user experience</li>
  <li>Monitor application performance and stability</li>
  <li>Detect, prevent, and resolve technical issues</li>
  <li>Comply with legal obligations</li>
</ul>

<h2>Data Storage and Security</h2>
<p>We take reasonable measures to protect information from unauthorized access,
alteration, disclosure, or destruction. However, no method of electronic transmission
or storage is completely secure.</p>

<h2>Third-Party Services</h2>
<p>The Service may use third-party providers for analytics, crash reporting, hosting,
or other operational purposes. These providers may process information solely to
provide services on our behalf.</p>

<h2>Data Retention</h2>
<p>We retain information only for as long as necessary to provide the Service, comply
with legal obligations, resolve disputes, and enforce agreements.</p>

<h2>Data Deletion</h2>
<p>Users have the right to request deletion of their personal data. To request deletion
of data associated with Straw Run, please contact us at:
<strong>support@strawrun.com</strong>.</p>
<p>If the application stores data only on the user's device, users may permanently
delete all stored data by uninstalling the application and clearing the application's
local storage.</p>

<h2>Your Rights</h2>
<p>Depending on your location, you may have rights regarding access, correction,
deletion, restriction, or portability of your personal data under applicable privacy
laws, including the GDPR.</p>

<h2>Children's Privacy</h2>
<p>The Service is not intended for children under the age of 18, and we do not knowingly
collect personal information from children.</p>

<h2>Changes to This Privacy Policy</h2>
<p>We may update this Privacy Policy from time to time. Changes become effective when
posted. Users are encouraged to review this policy periodically.</p>

<h2>Contact Us</h2>
<p><strong>Developer:</strong> Straw Run<br>
<strong>Email:</strong> support@strawrun.com</p>
</body></html>
''';

const String _supportHtml = '''
<!DOCTYPE html><html lang="en"><head>$_htmlHead<title>Support</title></head>
<body>
<h1>Support for Straw Run</h1>
<p>Need help or want to send us feedback? We're happy to hear from you.</p>
<h2>Contact</h2>
<p>Please reach out to our support team by email and we will get back to you as soon
as possible:</p>
<p><strong>Email:</strong> <a href="mailto:support@strawrun.com">support@strawrun.com</a></p>
<p class="muted">When contacting support, please describe your issue and include your
device model and Android version so we can assist you faster.</p>
</body></html>
''';
