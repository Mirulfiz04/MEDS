"""Self-check: a --subset run must not write over the app's model.  Run:  python test_trial_out.py"""
import os

import train_meds
import train_voice

for mod, name in ((train_meds, "model.tflite"), (train_voice, "voice_model.tflite")):
    assert os.path.isfile(os.path.join(mod.DEFAULT_OUT, name))            # default is this repo's assets/
    assert mod.safe_out(mod.DEFAULT_OUT, 1.0) == mod.DEFAULT_OUT          # full run updates the app
    assert mod.safe_out(mod.DEFAULT_OUT, 0.3) == mod.LOCAL_OUT            # trial run does not
    assert mod.safe_out("elsewhere", 0.3) == "elsewhere"                  # explicit --out is kept
print("ok")
