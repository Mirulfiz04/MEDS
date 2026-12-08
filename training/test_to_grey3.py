"""Self-check for the in-model greyscale layer.  Run:  python test_to_grey3.py
No ImageNet weights and no data needed, so it also runs in CI."""
import numpy as np
import tensorflow as tf

from train_meds import to_grey3

rgb = np.random.default_rng(0).uniform(-1, 1, (2, 224, 224, 3)).astype(np.float32)
out = to_grey3(tf.constant(rgb)).numpy()

assert out.shape == rgb.shape
assert np.allclose(out[..., 0], out[..., 1]) and np.allclose(out[..., 1], out[..., 2])  # grey x3
assert out.min() >= -1.0001 and out.max() <= 1.0001                                     # still [-1, 1]
# luma weights sum to 0.9999, so greying twice shifts values by <1e-3; that is fine
assert np.allclose(to_grey3(tf.constant(out)).numpy(), out, atol=1e-3)                  # grey stays grey
# a colour image and its pre-greyed copy must give (almost) the same model input
assert np.allclose(to_grey3(tf.constant(rgb)).numpy(), to_grey3(tf.constant(out)).numpy(), atol=1e-3)
print("ok")
