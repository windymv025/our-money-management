# Picked up by the Flutter Gradle plugin for release builds.
#
# Room 2.2.5 and WorkManager 2.7.0 (from the ads SDK) create these classes by
# reflection, but their own rules keep only the class. R8 in full mode then
# removes the constructor and the app crashes at startup.
-keep class * extends androidx.room.RoomDatabase {
    <init>();
}
-keep class * extends androidx.work.InputMerger {
    <init>();
}
