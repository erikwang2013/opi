# Speech engine runtime licences

This component contains the speech engine runtime used by opi's on-device speech input:

- sherpa-onnx (libsherpa-onnx-c-api / libsherpa-onnx-cxx-api): Apache-2.0
  https://github.com/k2-fsa/sherpa-onnx
- ONNX Runtime (onnxruntime): MIT
  https://github.com/microsoft/onnxruntime
- opi_asr / opi_asr_jni: MIT (opi project)

The files are downloaded on demand in Settings → Speech and verified against the
site manifest (size + SHA-256) before use.
