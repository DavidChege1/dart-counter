The offline speech model goes here. It's too big for GitHub, so fetch it with:

    dart run tool/fetch_voice_model.dart

Without it the app still builds, and voice scoring uses the phone's own recognizer.

Model: Parakeet TDT-CTC 110M by NVIDIA (CC BY 4.0), converted by the sherpa-onnx project.
