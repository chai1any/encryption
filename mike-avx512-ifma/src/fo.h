/* Wire-format experiment. All buffers have fixed sizes. This test uses
 * data-dependent branches and comparisons and is unsuitable for deployment. */
#include <ex.h>
#include <rng.h>
#include <stdio.h>
#include <string.h>

#if PUBLICKEY_BYTES == 160
#define PARAM "Fast-V"
#else
#define PARAM "Rigorous-V"
#endif

enum {
    MessageBytes = 32,
    CiphertextBytes = PUBLICKEY_BYTES + MessageBytes,
    CoinsDomain = 1,
    MaskDomain,
    KeyDomain,
    RejectDomain
};

int keygen_from_coins(public_key_t *, secret_key_t *, unsigned char *);

static void derive(unsigned char domain,
                   const unsigned char *first, size_t first_length,
                   const unsigned char *second, size_t second_length,
                   unsigned char *output, size_t output_length)
{
    const char suite[] = "Round5B MIKE FO format experiment " PARAM "";
    unsigned char buffer[sizeof suite + 1 + 2 * CiphertextBytes];
    memcpy(buffer, suite, sizeof suite);
    buffer[sizeof suite] = domain;
    memcpy(buffer + sizeof suite + 1, first, first_length);
    memcpy(buffer + sizeof suite + 1 + first_length, second, second_length);
    shake256(output, output_length, buffer, sizeof suite + 1 + first_length + second_length);
}

static int seal(const unsigned char recipient[PUBLICKEY_BYTES],
                const unsigned char message[MessageBytes],
                unsigned char ciphertext[CiphertextBytes])
{
    public_key_t ephemeral_public;
    secret_key_t ephemeral_secret;
    unsigned char coins[SECRETKEY_BYTES], secret[SECRETKEY_BYTES];
    unsigned char shared[SHARED_BYTES], pad[MessageBytes];

    derive(CoinsDomain, recipient, PUBLICKEY_BYTES, message, MessageBytes, coins, sizeof coins);
    if (!keygen_from_coins(&ephemeral_public, &ephemeral_secret, coins))
        return 0;
    public_key_to_bytes(ciphertext, &ephemeral_public);
    secret_key_to_bytes(secret, &ephemeral_secret);
    if (!mike_exchange(shared, recipient, secret))
        return 0;
    derive(MaskDomain, shared, sizeof shared, ciphertext, PUBLICKEY_BYTES, pad, sizeof pad);
    for (size_t i = 0; i < sizeof pad; i++)
        ciphertext[PUBLICKEY_BYTES + i] = message[i] ^ pad[i];
    return 1;
}

static int open_for_test(const unsigned char recipient[PUBLICKEY_BYTES],
                         const unsigned char secret[SECRETKEY_BYTES],
                         const unsigned char fallback[MessageBytes],
                         const unsigned char ciphertext[CiphertextBytes],
                         unsigned char key[MessageBytes])
{
    unsigned char shared[SHARED_BYTES], message[MessageBytes], pad[MessageBytes];
    unsigned char recomputed[CiphertextBytes];
    if (mike_exchange(shared, ciphertext, secret)) {
        derive(MaskDomain, shared, sizeof shared, ciphertext, PUBLICKEY_BYTES, pad, sizeof pad);
        for (size_t i = 0; i < sizeof pad; i++)
            message[i] = ciphertext[PUBLICKEY_BYTES + i] ^ pad[i];
        if (seal(recipient, message, recomputed) &&
            memcmp(recomputed, ciphertext, CiphertextBytes) == 0) {
            derive(KeyDomain, message, sizeof message, ciphertext, CiphertextBytes, key, MessageBytes);
            return 1;
        }
    }
    derive(RejectDomain, fallback, MessageBytes, ciphertext, CiphertextBytes, key, MessageBytes);
    return 0;
}

