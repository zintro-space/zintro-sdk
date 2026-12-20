# Public SDK API.
-keep class space.zintro.widget.ZintroWidgetConfiguration { *; }
-keep class space.zintro.widget.ZintroWidgetEvent { *; }
-keep class space.zintro.widget.ZintroWidgetCommand { *; }
-keep class space.zintro.widget.ZintroWidgetActivity { *; }
-keep class space.zintro.widget.ZintroWidgetView { *; }
-keep class space.zintro.widget.ZintroWidgetUrl { *; }
-keep class space.zintro.widget.ZintroWidgetBridge { *; }

# The JS bridge is called by name from the WebView.
-keepclassmembers class space.zintro.widget.ZintroWidgetView$Bridge {
    @android.webkit.JavascriptInterface <methods>;
}
