# Flutter Core
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.embedding.** { *; }

# Firebase & Firestore
-keepattributes Signature, InnerClasses, EnclosingMethod
-keep class com.google.firebase.** { *; }
-keep class com.google.protobuf.** { *; }
-keep class io.grpc.** { *; }

# Keep App Package classes
-keep class com.pkcoffee.shop.** { *; }

# OkHttp & Networking used by Firebase
-keepattributes *Annotation*
-dontwarn okhttp3.**
-keep class okhttp3.** { *; }
-dontwarn okio.**
-dontwarn sun.misc.Unsafe
-dontwarn javax.annotation.**
