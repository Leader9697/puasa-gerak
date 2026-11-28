# Release builds are shrunk by R8 (Flutter turns it on). Jetpack Glance runs its
# widget sessions on WorkManager, whose Room database is created by reflection.
# Without these rules R8 renames it and the app crashes at start-up
# ("Failed to create an instance of androidx.work.impl.WorkDatabase").
-keep class * extends androidx.room.RoomDatabase { <init>(); }
-keep class androidx.work.impl.WorkDatabase_Impl { *; }

# Glance creates the widget tap handler from its class name.
-keep class * implements androidx.glance.appwidget.action.ActionCallback { <init>(); }

# flutter_local_notifications stores scheduled reminders with Gson, which reads
# generic type info at runtime. R8 strips it unless kept, and every scheduling
# call then fails ("Failed to handle method call"), so no reminder shows.
-keepattributes Signature, InnerClasses, EnclosingMethod, *Annotation*
-keep class com.dexterous.** { *; }
-keep class com.google.gson.reflect.TypeToken { *; }
-keep class * extends com.google.gson.reflect.TypeToken

# Google login (Firebase Auth, signInWithProvider) encrypts the sign-in hand-off
# with Tink, which reads protobuf fields by name. R8 renamed them, so login
# failed before the account picker opened: "Failed to generate/retrieve public
# encryption key for Generic IDP flow".
-keep class com.google.crypto.tink.** { *; }
-keep class com.google.android.gms.internal.firebase-auth-api.** { *; }
-keep class com.google.android.gms.internal.firebase_auth_api.** { *; }
-keep class com.google.firebase.auth.** { *; }
-keepclassmembers class * extends com.google.protobuf.GeneratedMessageLite { <fields>; }
