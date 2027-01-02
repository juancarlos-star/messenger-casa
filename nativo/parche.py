import glob
def cambia(f, viejo, nuevo):
    s = open(f).read()
    assert viejo in s, viejo
    open(f, 'w').write(s.replace(viejo, nuevo, 1))
d = 'android/app/src/main/kotlin/xyz/jctecnologia/msn_casa/'
cambia(d + 'MainActivity.kt', 'super.configureFlutterEngine(flutterEngine)',
    'super.configureFlutterEngine(flutterEngine)\n        Recordatorios.canal(applicationContext, flutterEngine.dartExecutor.binaryMessenger)')
M = 'android/app/src/main/AndroidManifest.xml'
p = '<uses-permission android:name="android.permission.%s"/>\n    '
cambia(M, '<application', ''.join(p % x for x in ('USE_EXACT_ALARM', 'RECEIVE_BOOT_COMPLETED', 'REQUEST_INSTALL_PACKAGES')) + '<application')
cambia(M, '</application>', '''    <receiver android:name=".ReceptorRecordatorio" android:exported="false"><intent-filter><action android:name="android.intent.action.BOOT_COMPLETED"/><action android:name="android.intent.action.MY_PACKAGE_REPLACED"/></intent-filter></receiver>
        <activity android:name=".VerRecordatorio" android:exported="false" android:excludeFromRecents="true" android:taskAffinity="" android:theme="@android:style/Theme.Translucent.NoTitleBar"/>
    </application>''')
# Canal propio para los avisos de noticias (con el sonido normal del móvil)
cambia(d + 'MainActivity.kt', 'canalLlamadas()',
    'canalLlamadas()\n        if (Build.VERSION.SDK_INT >= 26) getSystemService(NotificationManager::class.java).createNotificationChannel(NotificationChannel("noticias", "Noticias", NotificationManager.IMPORTANCE_DEFAULT))')
