#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface AngelaLlamaMtmdRuntime : NSObject

- (BOOL)loadModelAtPath:(NSString *)modelPath
             mmprojPath:(NSString *)mmprojPath
                  error:(NSError * _Nullable __autoreleasing *)error;

- (nullable NSString *)runImageInferenceAtPath:(NSString *)imagePath
                                        prompt:(NSString *)prompt
                                     maxTokens:(NSInteger)maxTokens
                                         error:(NSError * _Nullable __autoreleasing *)error;

@end

NS_ASSUME_NONNULL_END
