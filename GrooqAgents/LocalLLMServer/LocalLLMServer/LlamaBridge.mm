//
//  LlamaBridge.m
//  LocalLLMServer
//
//  Created by Anussha on 06/07/26.
//
#import "LlamaBridge.h"
#include "llama.h"
#include <string>
#include <vector>

static llama_model *g_model = nullptr;
static llama_context *g_ctx = nullptr;
static const llama_vocab *g_vocab = nullptr;

@implementation LlamaBridge

+ (BOOL)loadModelAtPath:(NSString *)path {
    llama_backend_init();

    llama_model_params modelParams = llama_model_default_params();
    modelParams.n_gpu_layers = 0; // CPU only

    const char *cPath = [path UTF8String];
    g_model = llama_model_load_from_file(cPath, modelParams);
    if (!g_model) {
        NSLog(@"Failed to load model at %@", path);
        return NO;
    }

    g_vocab = llama_model_get_vocab(g_model);

    llama_context_params ctxParams = llama_context_default_params();
    ctxParams.n_ctx = 2048;
    ctxParams.n_batch = 512;

    g_ctx = llama_init_from_model(g_model, ctxParams);
    if (!g_ctx) {
        NSLog(@"Failed to create context");
        return NO;
    }

    NSLog(@"Model loaded successfully");
    return YES;
}

+ (NSString *)runInference:(NSString *)prompt maxTokens:(int)maxTokens {
    if (!g_ctx || !g_model) {
        return @"Error: model not loaded";
    }

    std::string promptStr = [prompt UTF8String];

    int nTokensMax = (int)promptStr.size() + 32;
    std::vector<llama_token> tokens(nTokensMax);
    int nTokens = llama_tokenize(g_vocab, promptStr.c_str(), (int)promptStr.size(),
                                   tokens.data(), nTokensMax, true, true);
    if (nTokens < 0) {
        return @"Error: tokenize failed";
    }
    tokens.resize(nTokens);

    llama_batch batch = llama_batch_get_one(tokens.data(), nTokens);
    if (llama_decode(g_ctx, batch) != 0) {
        return @"Error: initial decode failed";
    }

    std::string result;
    llama_token newToken;

    for (int i = 0; i < maxTokens; i++) {
        int nVocab = llama_vocab_n_tokens(g_vocab);
        float *logits = llama_get_logits_ith(g_ctx, -1);

        llama_token bestToken = 0;
        float bestLogit = logits[0];
        for (int t = 1; t < nVocab; t++) {
            if (logits[t] > bestLogit) {
                bestLogit = logits[t];
                bestToken = t;
            }
        }
        newToken = bestToken;

        if (llama_vocab_is_eog(g_vocab, newToken)) {
            break;
        }

        char buf[256];
        int len = llama_token_to_piece(g_vocab, newToken, buf, sizeof(buf), 0, true);
        if (len > 0) {
            result.append(buf, len);
        }

        llama_batch nextBatch = llama_batch_get_one(&newToken, 1);
        if (llama_decode(g_ctx, nextBatch) != 0) {
            break;
        }
    }

    return [NSString stringWithUTF8String:result.c_str()];
}

@end

