//
//  LlamaBridge.h
//  LocalLLMServer
//
//  Created by Anussha on 06/07/26.
//

#ifndef LlamaBridge_h
#define LlamaBridge_h

#import <Foundation/Foundation.h>

@interface LlamaBridge : NSObject

+ (BOOL)loadModelAtPath:(NSString *)path;
+ (NSString *)runInference:(NSString *)prompt maxTokens:(int)maxTokens;

@end
#endif /* LlamaBridge_h */
