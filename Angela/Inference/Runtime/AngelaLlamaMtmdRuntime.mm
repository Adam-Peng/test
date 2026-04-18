#import "AngelaLlamaMtmdRuntime.h"

#import <Foundation/Foundation.h>
#import <TargetConditionals.h>

#import <ggml.h>
#import <llama.h>
#import <mtmd-helper.h>
#import <mtmd.h>

#include <mutex>
#include <string>
#include <vector>

static NSString * const AngelaLlamaMtmdRuntimeErrorDomain = @"AngelaLlamaMtmdRuntime";

typedef NS_ENUM(NSInteger, AngelaLlamaMtmdRuntimeErrorCode) {
    AngelaLlamaMtmdRuntimeErrorCodeModelLoadFailed = 1,
    AngelaLlamaMtmdRuntimeErrorCodeContextInitFailed = 2,
    AngelaLlamaMtmdRuntimeErrorCodeVisionInitFailed = 3,
    AngelaLlamaMtmdRuntimeErrorCodeVisionUnsupported = 4,
    AngelaLlamaMtmdRuntimeErrorCodeImageLoadFailed = 5,
    AngelaLlamaMtmdRuntimeErrorCodePromptFormatFailed = 6,
    AngelaLlamaMtmdRuntimeErrorCodeTokenizeFailed = 7,
    AngelaLlamaMtmdRuntimeErrorCodePromptEvalFailed = 8,
    AngelaLlamaMtmdRuntimeErrorCodeDecodeFailed = 9,
    AngelaLlamaMtmdRuntimeErrorCodeModelNotLoaded = 10,
    AngelaLlamaMtmdRuntimeErrorCodeSamplerInitFailed = 11,
};

namespace {

std::once_flag gBackendInitOnce;

#if TARGET_OS_SIMULATOR
constexpr bool kAngelaRuntimeUsesGPU = false;
#else
constexpr bool kAngelaRuntimeUsesGPU = true;
#endif

NSError * MakeRuntimeError(AngelaLlamaMtmdRuntimeErrorCode code, NSString * description) {
    return [NSError errorWithDomain:AngelaLlamaMtmdRuntimeErrorDomain
                               code:code
                           userInfo:@{NSLocalizedDescriptionKey: description}];
}

std::string PieceToString(const llama_vocab * vocab, llama_token token) {
    std::vector<char> buffer(256);
    int32_t written = llama_token_to_piece(vocab, token, buffer.data(), (int32_t) buffer.size(), 0, true);
    if (written < 0) {
        buffer.resize((size_t) -written);
        written = llama_token_to_piece(vocab, token, buffer.data(), (int32_t) buffer.size(), 0, true);
    }

    if (written <= 0) {
        return {};
    }

    return std::string(buffer.data(), (size_t) written);
}

std::string ApplyChatTemplate(const llama_model * model, const std::string & content) {
    const char * chatTemplate = llama_model_chat_template(model, nullptr);
    if (chatTemplate == nullptr) {
        return content;
    }

    llama_chat_message message = {
        .role = "user",
        .content = content.c_str(),
    };

    int32_t capacity = std::max<int32_t>(4096, (int32_t) content.size() * 4);
    std::vector<char> buffer((size_t) capacity);

    while (true) {
        int32_t required = llama_chat_apply_template(
            chatTemplate,
            &message,
            1,
            true,
            buffer.data(),
            (int32_t) buffer.size()
        );

        if (required < 0) {
            return {};
        }

        if (required < (int32_t) buffer.size()) {
            return std::string(buffer.data(), (size_t) required);
        }

        buffer.resize((size_t) required + 1);
    }
}

void PopulateSingleTokenBatch(llama_batch & batch, llama_token token, llama_pos position) {
    batch.n_tokens = 1;
    batch.token[0] = token;
    batch.pos[0] = position;
    batch.n_seq_id[0] = 1;
    batch.seq_id[0][0] = 0;
    batch.logits[0] = 1;
}

} // namespace

@interface AngelaLlamaMtmdRuntime () {
    llama_model * _model;
    llama_context * _context;
    mtmd_context * _visionContext;
    llama_sampler * _sampler;
    const llama_vocab * _vocab;
    int32_t _nThreads;
}
@end

@implementation AngelaLlamaMtmdInferenceResult

- (instancetype)initWithOutputText:(NSString *)outputText
                   generatedTokens:(NSInteger)generatedTokens {
    self = [super init];
    if (self != nil) {
        _outputText = [outputText copy];
        _generatedTokens = generatedTokens;
    }
    return self;
}

@end

@implementation AngelaLlamaMtmdRuntime

- (void)resetState {
    if (_sampler != nullptr) {
        llama_sampler_free(_sampler);
        _sampler = nullptr;
    }
    if (_visionContext != nullptr) {
        mtmd_free(_visionContext);
        _visionContext = nullptr;
    }
    if (_context != nullptr) {
        llama_free(_context);
        _context = nullptr;
    }
    if (_model != nullptr) {
        llama_model_free(_model);
        _model = nullptr;
    }
    _vocab = nullptr;
}

- (instancetype)init {
    self = [super init];
    if (self != nil) {
        std::call_once(gBackendInitOnce, [] {
            llama_backend_init();
        });
        _model = nullptr;
        _context = nullptr;
        _visionContext = nullptr;
        _sampler = nullptr;
        _vocab = nullptr;
        _nThreads = MAX(1, (int32_t) NSProcessInfo.processInfo.activeProcessorCount);
    }
    return self;
}

- (void)dealloc {
    [self resetState];
}

- (BOOL)loadModelAtPath:(NSString *)modelPath
             mmprojPath:(NSString *)mmprojPath
                  error:(NSError * _Nullable __autoreleasing *)error {
    [self resetState];
    NSLog(@"[AngelaRuntime] loadModel start gpu=%@", kAngelaRuntimeUsesGPU ? @"true" : @"false");

    llama_model_params modelParams = llama_model_default_params();
    modelParams.n_gpu_layers = kAngelaRuntimeUsesGPU ? -1 : 0;
    modelParams.use_mmap = true;
    modelParams.use_mlock = false;

    _model = llama_model_load_from_file(modelPath.fileSystemRepresentation, modelParams);
    if (_model == nullptr) {
        if (error != nullptr) {
            *error = MakeRuntimeError(AngelaLlamaMtmdRuntimeErrorCodeModelLoadFailed, @"无法加载 GGUF 模型文件。");
        }
        return NO;
    }

    llama_context_params contextParams = llama_context_default_params();
    contextParams.n_ctx = 4096;
    contextParams.n_batch = 1024;
    contextParams.n_ubatch = 512;
    contextParams.n_seq_max = 1;
    contextParams.n_threads = _nThreads;
    contextParams.n_threads_batch = _nThreads;
    contextParams.flash_attn_type = kAngelaRuntimeUsesGPU ? LLAMA_FLASH_ATTN_TYPE_AUTO : LLAMA_FLASH_ATTN_TYPE_DISABLED;
    contextParams.offload_kqv = kAngelaRuntimeUsesGPU;
    contextParams.op_offload = kAngelaRuntimeUsesGPU;

    _context = llama_init_from_model(_model, contextParams);
    if (_context == nullptr) {
        if (error != nullptr) {
            *error = MakeRuntimeError(AngelaLlamaMtmdRuntimeErrorCodeContextInitFailed, @"无法创建 llama 上下文。");
        }
        [self resetState];
        return NO;
    }

    mtmd_context_params visionParams = mtmd_context_params_default();
    visionParams.use_gpu = kAngelaRuntimeUsesGPU;
    visionParams.n_threads = _nThreads;
    visionParams.print_timings = true;
    visionParams.warmup = false;
    visionParams.flash_attn_type = kAngelaRuntimeUsesGPU ? LLAMA_FLASH_ATTN_TYPE_AUTO : LLAMA_FLASH_ATTN_TYPE_DISABLED;

    _visionContext = mtmd_init_from_file(mmprojPath.fileSystemRepresentation, _model, visionParams);
    if (_visionContext == nullptr) {
        if (error != nullptr) {
            *error = MakeRuntimeError(AngelaLlamaMtmdRuntimeErrorCodeVisionInitFailed, @"无法加载 mmproj 文件。");
        }
        [self resetState];
        return NO;
    }

    if (!mtmd_support_vision(_visionContext)) {
        if (error != nullptr) {
            *error = MakeRuntimeError(AngelaLlamaMtmdRuntimeErrorCodeVisionUnsupported, @"当前模型不支持视觉输入。");
        }
        [self resetState];
        return NO;
    }

    _vocab = llama_model_get_vocab(_model);

    auto * samplerChain = llama_sampler_chain_init(llama_sampler_chain_default_params());
    if (samplerChain == nullptr) {
        if (error != nullptr) {
            *error = MakeRuntimeError(AngelaLlamaMtmdRuntimeErrorCodeSamplerInitFailed, @"无法创建采样器。");
        }
        [self resetState];
        return NO;
    }
    llama_sampler_chain_add(samplerChain, llama_sampler_init_penalties(
        /* last_n       */ 64,
        /* repeat       */ 1.3f,
        /* freq         */ 0.0f,
        /* presence     */ 0.0f
    ));
    llama_sampler_chain_add(samplerChain, llama_sampler_init_greedy());
    _sampler = samplerChain;

    NSLog(@"[AngelaRuntime] loadModel finished sampler=%@", _sampler != nullptr ? @"ready" : @"null");
    return YES;
}

- (AngelaLlamaMtmdInferenceResult *)runImageInferenceAtPath:(NSString *)imagePath
                                                     prompt:(NSString *)prompt
                                                  maxTokens:(NSInteger)maxTokens
                                                      error:(NSError * _Nullable __autoreleasing *)error {
    if (_model == nullptr || _context == nullptr || _visionContext == nullptr || _sampler == nullptr || _vocab == nullptr) {
        if (error != nullptr) {
            *error = MakeRuntimeError(AngelaLlamaMtmdRuntimeErrorCodeModelNotLoaded, @"模型还没有完成加载。");
        }
        return nil;
    }

    const CFAbsoluteTime tStart = CFAbsoluteTimeGetCurrent();
    NSLog(@"[AngelaRuntime] runImageInference start");

    mtmd_bitmap * bitmap = mtmd_helper_bitmap_init_from_file(_visionContext, imagePath.fileSystemRepresentation);
    if (bitmap == nullptr) {
        if (error != nullptr) {
            *error = MakeRuntimeError(AngelaLlamaMtmdRuntimeErrorCodeImageLoadFailed, @"无法读取测试图片。");
        }
        return nil;
    }

    const CFAbsoluteTime tBitmap = CFAbsoluteTimeGetCurrent();

    const mtmd_bitmap * bitmaps[] = { bitmap };
    const std::string rawPrompt = std::string(mtmd_default_marker()) + prompt.UTF8String;
    const std::string formattedPrompt = ApplyChatTemplate(_model, rawPrompt);
    if (formattedPrompt.empty()) {
        mtmd_bitmap_free(bitmap);
        if (error != nullptr) {
            *error = MakeRuntimeError(AngelaLlamaMtmdRuntimeErrorCodePromptFormatFailed, @"无法套用模型自带 chat template。");
        }
        return nil;
    }

    llama_memory_clear(llama_get_memory(_context), true);
    llama_sampler_reset(_sampler);

    mtmd_input_text inputText = {
        .text = formattedPrompt.c_str(),
        .add_special = true,
        .parse_special = true,
    };

    mtmd_input_chunks * chunks = mtmd_input_chunks_init();
    const int32_t tokenizeResult = mtmd_tokenize(_visionContext, chunks, &inputText, bitmaps, 1);
    mtmd_bitmap_free(bitmap);
    if (tokenizeResult != 0) {
        mtmd_input_chunks_free(chunks);
        if (error != nullptr) {
            *error = MakeRuntimeError(AngelaLlamaMtmdRuntimeErrorCodeTokenizeFailed, [NSString stringWithFormat:@"图片 prompt tokenize 失败，错误码 %d。", tokenizeResult]);
        }
        return nil;
    }

    const CFAbsoluteTime tTokenize = CFAbsoluteTimeGetCurrent();

    llama_pos newNPast = 0;
    const int32_t evalResult = mtmd_helper_eval_chunks(
        _visionContext,
        _context,
        chunks,
        0,
        0,
        1024,
        true,
        &newNPast
    );
    mtmd_input_chunks_free(chunks);
    if (evalResult != 0) {
        if (error != nullptr) {
            *error = MakeRuntimeError(AngelaLlamaMtmdRuntimeErrorCodePromptEvalFailed, [NSString stringWithFormat:@"图片 prompt 评估失败，错误码 %d。", evalResult]);
        }
        return nil;
    }

    const CFAbsoluteTime tEval = CFAbsoluteTimeGetCurrent();

    std::string output;
    llama_batch batch = llama_batch_init(1, 0, 1);
    llama_pos nPast = newNPast;
    NSInteger generatedTokens = 0;

    for (NSInteger step = 0; step < maxTokens; step += 1) {
        const llama_token token = llama_sampler_sample(_sampler, _context, -1);
        if (llama_vocab_is_eog(_vocab, token)) {
            break;
        }

        output += PieceToString(_vocab, token);
        llama_sampler_accept(_sampler, token);
        generatedTokens += 1;

        PopulateSingleTokenBatch(batch, token, nPast);
        const int32_t decodeResult = llama_decode(_context, batch);
        if (decodeResult != 0) {
            llama_batch_free(batch);
            if (error != nullptr) {
                *error = MakeRuntimeError(AngelaLlamaMtmdRuntimeErrorCodeDecodeFailed, [NSString stringWithFormat:@"解码失败，错误码 %d。", decodeResult]);
            }
            return nil;
        }
        nPast += 1;
    }

    llama_batch_free(batch);

    const CFAbsoluteTime tDecode = CFAbsoluteTimeGetCurrent();

    NSString * result = [[NSString alloc] initWithBytes:output.data()
                                                 length:output.size()
                                               encoding:NSUTF8StringEncoding];
    NSLog(@"[AngelaRuntime] runImageInference finished bitmap=%dms tokenize=%dms eval=%dms decode=%dms(%ldtok) total=%dms",
          (int)((tBitmap - tStart) * 1000),
          (int)((tTokenize - tBitmap) * 1000),
          (int)((tEval - tTokenize) * 1000),
          (int)((tDecode - tEval) * 1000),
          (long)generatedTokens,
          (int)((tDecode - tStart) * 1000));
    return [[AngelaLlamaMtmdInferenceResult alloc] initWithOutputText:(result ?: @"")
                                                      generatedTokens:generatedTokens];
}

@end
