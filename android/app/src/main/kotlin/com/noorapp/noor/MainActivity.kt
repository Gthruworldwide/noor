package com.noorapp.noor

import com.ryanheise.audioservice.AudioServiceActivity

// audio_service needs the shared FlutterEngine supplied by this base class;
// plain FlutterActivity makes AudioService.init fail during release startup.
class MainActivity : AudioServiceActivity()
