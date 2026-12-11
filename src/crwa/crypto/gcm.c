#include <openssl/evp.h>

/* Encrypts. Writes ciphertext to out and the 16-byte tag to tag. Returns length or -1. */
int crwa_gcm_encrypt(const unsigned char *key, const unsigned char *iv, int ivlen,
                     const unsigned char *aad, int aadlen,
                     const unsigned char *in, int inlen,
                     unsigned char *out, unsigned char *tag) {
  EVP_CIPHER_CTX *ctx = EVP_CIPHER_CTX_new();
  int outl = 0, total = 0, ok = -1;
  if (!ctx) return -1;
  if (EVP_EncryptInit_ex(ctx, EVP_aes_256_gcm(), NULL, NULL, NULL) != 1) goto done;
  if (EVP_CIPHER_CTX_ctrl(ctx, EVP_CTRL_GCM_SET_IVLEN, ivlen, NULL) != 1) goto done;
  if (EVP_EncryptInit_ex(ctx, NULL, NULL, key, iv) != 1) goto done;
  if (aadlen > 0 && EVP_EncryptUpdate(ctx, NULL, &outl, aad, aadlen) != 1) goto done;
  if (inlen > 0) {
    if (EVP_EncryptUpdate(ctx, out, &outl, in, inlen) != 1) goto done;
    total = outl;
  }
  if (EVP_EncryptFinal_ex(ctx, out + total, &outl) != 1) goto done;
  total += outl;
  if (EVP_CIPHER_CTX_ctrl(ctx, EVP_CTRL_GCM_GET_TAG, 16, tag) != 1) goto done;
  ok = total;
done:
  EVP_CIPHER_CTX_free(ctx);
  return ok;
}

/* Decrypts and verifies the tag. Returns length, or -1 if authentication fails. */
int crwa_gcm_decrypt(const unsigned char *key, const unsigned char *iv, int ivlen,
                     const unsigned char *aad, int aadlen,
                     const unsigned char *in, int inlen,
                     const unsigned char *tag,
                     unsigned char *out) {
  EVP_CIPHER_CTX *ctx = EVP_CIPHER_CTX_new();
  int outl = 0, total = 0, ok = -1;
  if (!ctx) return -1;
  if (EVP_DecryptInit_ex(ctx, EVP_aes_256_gcm(), NULL, NULL, NULL) != 1) goto done;
  if (EVP_CIPHER_CTX_ctrl(ctx, EVP_CTRL_GCM_SET_IVLEN, ivlen, NULL) != 1) goto done;
  if (EVP_DecryptInit_ex(ctx, NULL, NULL, key, iv) != 1) goto done;
  if (aadlen > 0 && EVP_DecryptUpdate(ctx, NULL, &outl, aad, aadlen) != 1) goto done;
  if (inlen > 0) {
    if (EVP_DecryptUpdate(ctx, out, &outl, in, inlen) != 1) goto done;
    total = outl;
  }
  if (EVP_CIPHER_CTX_ctrl(ctx, EVP_CTRL_GCM_SET_TAG, 16, (void *)tag) != 1) goto done;
  if (EVP_DecryptFinal_ex(ctx, out + total, &outl) <= 0) goto done;
  total += outl;
  ok = total;
done:
  EVP_CIPHER_CTX_free(ctx);
  return ok;
}
