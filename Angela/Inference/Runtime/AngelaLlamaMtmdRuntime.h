#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface AngelaLlamaMtmdInferenceResult : NSObject

@property (nonatomic, copy, readonly) NSString * outputText;
@property (nonatomic, assign, readonly) NSInteger generatedTokens;

- (instancetype)initWithOutputText:(NSString *)outputText
                   generatedTokens:(NSInteger)generatedTokens;

@end

@interface AngelaLlamaMtmdRuntime : NSObject

- (BOOL)loadModelAtPath:(NSString *)modelPath
             mmprojPath:(NSString *)mmprojPath
                  error:(NSError * _Nullable __autoreleasing *)error;

- (nullable AngelaLlamaMtmdInferenceResult *)runImageInferenceAtPath:(NSString *)imagePath
                                                              prompt:(NSString *)prompt
                                                           maxTokens:(NSInteger)maxTokens
                                                               error:(NSError * _Nullable __autoreleasing *)error;

@end

NS_ASSUME_NONNULL_END
