#import <Foundation/NSArray.h>
#import <Foundation/NSDictionary.h>
#import <Foundation/NSError.h>
#import <Foundation/NSObject.h>
#import <Foundation/NSSet.h>
#import <Foundation/NSString.h>
#import <Foundation/NSValue.h>

@class PPRHostCompletion, PPRHostConfig, PPRHostResponse, PPRKotlinArray<T>, PPRKotlinException, PPRKotlinIllegalStateException, PPRKotlinRuntimeException, PPRKotlinThrowable, PPRRewardsPageColors, UIViewController;

@protocol PPRHostCallbacks, PPRHostRequest, PPRIosHostApi, PPRKotlinIterator;

NS_ASSUME_NONNULL_BEGIN
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wunknown-warning-option"
#pragma clang diagnostic ignored "-Wincompatible-property-type"
#pragma clang diagnostic ignored "-Wnullability"

#pragma push_macro("_Nullable_result")
#if !__has_feature(nullability_nullable_result)
#undef _Nullable_result
#define _Nullable_result _Nullable
#endif

__attribute__((swift_name("KotlinBase")))
@interface PPRBase : NSObject
- (instancetype)init __attribute__((unavailable));
+ (instancetype)new __attribute__((unavailable));
+ (void)initialize __attribute__((objc_requires_super));
@end

@interface PPRBase (PPRBaseCopying) <NSCopying>
@end

__attribute__((swift_name("KotlinMutableSet")))
@interface PPRMutableSet<ObjectType> : NSMutableSet<ObjectType>
@end

__attribute__((swift_name("KotlinMutableDictionary")))
@interface PPRMutableDictionary<KeyType, ObjectType> : NSMutableDictionary<KeyType, ObjectType>
@end

@interface NSError (NSErrorPPRKotlinException)
@property (readonly) id _Nullable kotlinException;
@end

__attribute__((swift_name("KotlinNumber")))
@interface PPRNumber : NSNumber
- (instancetype)initWithChar:(char)value __attribute__((unavailable));
- (instancetype)initWithUnsignedChar:(unsigned char)value __attribute__((unavailable));
- (instancetype)initWithShort:(short)value __attribute__((unavailable));
- (instancetype)initWithUnsignedShort:(unsigned short)value __attribute__((unavailable));
- (instancetype)initWithInt:(int)value __attribute__((unavailable));
- (instancetype)initWithUnsignedInt:(unsigned int)value __attribute__((unavailable));
- (instancetype)initWithLong:(long)value __attribute__((unavailable));
- (instancetype)initWithUnsignedLong:(unsigned long)value __attribute__((unavailable));
- (instancetype)initWithLongLong:(long long)value __attribute__((unavailable));
- (instancetype)initWithUnsignedLongLong:(unsigned long long)value __attribute__((unavailable));
- (instancetype)initWithFloat:(float)value __attribute__((unavailable));
- (instancetype)initWithDouble:(double)value __attribute__((unavailable));
- (instancetype)initWithBool:(BOOL)value __attribute__((unavailable));
- (instancetype)initWithInteger:(NSInteger)value __attribute__((unavailable));
- (instancetype)initWithUnsignedInteger:(NSUInteger)value __attribute__((unavailable));
+ (instancetype)numberWithChar:(char)value __attribute__((unavailable));
+ (instancetype)numberWithUnsignedChar:(unsigned char)value __attribute__((unavailable));
+ (instancetype)numberWithShort:(short)value __attribute__((unavailable));
+ (instancetype)numberWithUnsignedShort:(unsigned short)value __attribute__((unavailable));
+ (instancetype)numberWithInt:(int)value __attribute__((unavailable));
+ (instancetype)numberWithUnsignedInt:(unsigned int)value __attribute__((unavailable));
+ (instancetype)numberWithLong:(long)value __attribute__((unavailable));
+ (instancetype)numberWithUnsignedLong:(unsigned long)value __attribute__((unavailable));
+ (instancetype)numberWithLongLong:(long long)value __attribute__((unavailable));
+ (instancetype)numberWithUnsignedLongLong:(unsigned long long)value __attribute__((unavailable));
+ (instancetype)numberWithFloat:(float)value __attribute__((unavailable));
+ (instancetype)numberWithDouble:(double)value __attribute__((unavailable));
+ (instancetype)numberWithBool:(BOOL)value __attribute__((unavailable));
+ (instancetype)numberWithInteger:(NSInteger)value __attribute__((unavailable));
+ (instancetype)numberWithUnsignedInteger:(NSUInteger)value __attribute__((unavailable));
@end

__attribute__((swift_name("KotlinByte")))
@interface PPRByte : PPRNumber
- (instancetype)initWithChar:(char)value;
+ (instancetype)numberWithChar:(char)value;
@end

__attribute__((swift_name("KotlinUByte")))
@interface PPRUByte : PPRNumber
- (instancetype)initWithUnsignedChar:(unsigned char)value;
+ (instancetype)numberWithUnsignedChar:(unsigned char)value;
@end

__attribute__((swift_name("KotlinShort")))
@interface PPRShort : PPRNumber
- (instancetype)initWithShort:(short)value;
+ (instancetype)numberWithShort:(short)value;
@end

__attribute__((swift_name("KotlinUShort")))
@interface PPRUShort : PPRNumber
- (instancetype)initWithUnsignedShort:(unsigned short)value;
+ (instancetype)numberWithUnsignedShort:(unsigned short)value;
@end

__attribute__((swift_name("KotlinInt")))
@interface PPRInt : PPRNumber
- (instancetype)initWithInt:(int)value;
+ (instancetype)numberWithInt:(int)value;
@end

__attribute__((swift_name("KotlinUInt")))
@interface PPRUInt : PPRNumber
- (instancetype)initWithUnsignedInt:(unsigned int)value;
+ (instancetype)numberWithUnsignedInt:(unsigned int)value;
@end

__attribute__((swift_name("KotlinLong")))
@interface PPRLong : PPRNumber
- (instancetype)initWithLongLong:(long long)value;
+ (instancetype)numberWithLongLong:(long long)value;
@end

__attribute__((swift_name("KotlinULong")))
@interface PPRULong : PPRNumber
- (instancetype)initWithUnsignedLongLong:(unsigned long long)value;
+ (instancetype)numberWithUnsignedLongLong:(unsigned long long)value;
@end

__attribute__((swift_name("KotlinFloat")))
@interface PPRFloat : PPRNumber
- (instancetype)initWithFloat:(float)value;
+ (instancetype)numberWithFloat:(float)value;
@end

__attribute__((swift_name("KotlinDouble")))
@interface PPRDouble : PPRNumber
- (instancetype)initWithDouble:(double)value;
+ (instancetype)numberWithDouble:(double)value;
@end

__attribute__((swift_name("KotlinBoolean")))
@interface PPRBoolean : PPRNumber
- (instancetype)initWithBool:(BOOL)value;
+ (instancetype)numberWithBool:(BOOL)value;
@end

__attribute__((swift_name("HostApi")))
@protocol PPRHostApi
@required

/** path không có "/" đầu, vd. "v1/rewards". Ném HostNetworkException khi không có mạng; mã HTTP lỗi vẫn trả về bình thường.
 *
 * @note This method converts instances of CancellationException to errors.
 * Other uncaught Kotlin exceptions are fatal.
*/
- (void)sendMethod:(NSString *)method path:(NSString *)path body:(NSString * _Nullable)body completionHandler:(void (^)(PPRHostResponse * _Nullable, NSError * _Nullable))completionHandler __attribute__((swift_name("send(method:path:body:completionHandler:)")));
@end

__attribute__((swift_name("HostCallbacks")))
@protocol PPRHostCallbacks
@required
- (void)onClose __attribute__((swift_name("onClose()")));
- (void)onCreditChangedBalance:(int32_t)balance __attribute__((swift_name("onCreditChanged(balance:)")));
- (void)onOpenTopup __attribute__((swift_name("onOpenTopup()")));

/** "rewards" | "cart": app chính ghi screen_viewed */
- (void)onScreenViewedScreen:(NSString *)screen __attribute__((swift_name("onScreenViewed(screen:)")));
@end

__attribute__((objc_subclassing_restricted))
__attribute__((swift_name("HostCompletion")))
@interface PPRHostCompletion : PPRBase
- (void)failureMessage:(NSString *)message __attribute__((swift_name("failure(message:)")));
- (void)networkError __attribute__((swift_name("networkError()")));
- (void)successStatus:(int32_t)status body:(NSString * _Nullable)body __attribute__((swift_name("success(status:body:)")));
@end

__attribute__((objc_subclassing_restricted))
__attribute__((swift_name("HostConfig")))
@interface PPRHostConfig : PPRBase
- (instancetype)initWithLanguage:(NSString *)language colors:(PPRRewardsPageColors *)colors startPath:(NSString *)startPath showBadge:(BOOL)showBadge __attribute__((swift_name("init(language:colors:startPath:showBadge:)"))) __attribute__((objc_designated_initializer));
- (PPRHostConfig *)doCopyLanguage:(NSString *)language colors:(PPRRewardsPageColors *)colors startPath:(NSString *)startPath showBadge:(BOOL)showBadge __attribute__((swift_name("doCopy(language:colors:startPath:showBadge:)")));
- (BOOL)isEqual:(id _Nullable)other __attribute__((swift_name("isEqual(_:)")));
- (NSUInteger)hash __attribute__((swift_name("hash()")));
- (NSString *)description __attribute__((swift_name("description()")));
@property (readonly) PPRRewardsPageColors *colors __attribute__((swift_name("colors")));

/** "en" | "vi" */
@property (readonly) NSString *language __attribute__((swift_name("language")));

/** Vẽ nhãn công nghệ cho người test; app chính tắt ở prod. */
@property (readonly) BOOL showBadge __attribute__((swift_name("showBadge")));

/** "rewards" | "rewards/cart" */
@property (readonly) NSString *startPath __attribute__((swift_name("startPath")));
@end

__attribute__((swift_name("KotlinThrowable")))
@interface PPRKotlinThrowable : PPRBase
- (instancetype)init __attribute__((swift_name("init()"))) __attribute__((objc_designated_initializer));
+ (instancetype)new __attribute__((availability(swift, unavailable, message="use object initializers instead")));
- (instancetype)initWithMessage:(NSString * _Nullable)message __attribute__((swift_name("init(message:)"))) __attribute__((objc_designated_initializer));
- (instancetype)initWithCause:(PPRKotlinThrowable * _Nullable)cause __attribute__((swift_name("init(cause:)"))) __attribute__((objc_designated_initializer));
- (instancetype)initWithMessage:(NSString * _Nullable)message cause:(PPRKotlinThrowable * _Nullable)cause __attribute__((swift_name("init(message:cause:)"))) __attribute__((objc_designated_initializer));

/**
 * @note annotations
 *   kotlin.experimental.ExperimentalNativeApi
*/
- (PPRKotlinArray<NSString *> *)getStackTrace __attribute__((swift_name("getStackTrace()")));
- (void)printStackTrace __attribute__((swift_name("printStackTrace()")));
- (NSString *)description __attribute__((swift_name("description()")));
@property (readonly) PPRKotlinThrowable * _Nullable cause __attribute__((swift_name("cause")));
@property (readonly) NSString * _Nullable message __attribute__((swift_name("message")));
- (NSError *)asError __attribute__((swift_name("asError()")));
@end

__attribute__((swift_name("KotlinException")))
@interface PPRKotlinException : PPRKotlinThrowable
- (instancetype)init __attribute__((swift_name("init()"))) __attribute__((objc_designated_initializer));
+ (instancetype)new __attribute__((availability(swift, unavailable, message="use object initializers instead")));
- (instancetype)initWithMessage:(NSString * _Nullable)message __attribute__((swift_name("init(message:)"))) __attribute__((objc_designated_initializer));
- (instancetype)initWithCause:(PPRKotlinThrowable * _Nullable)cause __attribute__((swift_name("init(cause:)"))) __attribute__((objc_designated_initializer));
- (instancetype)initWithMessage:(NSString * _Nullable)message cause:(PPRKotlinThrowable * _Nullable)cause __attribute__((swift_name("init(message:cause:)"))) __attribute__((objc_designated_initializer));
@end

__attribute__((objc_subclassing_restricted))
__attribute__((swift_name("HostNetworkException")))
@interface PPRHostNetworkException : PPRKotlinException
- (instancetype)init __attribute__((swift_name("init()"))) __attribute__((objc_designated_initializer));
+ (instancetype)new __attribute__((availability(swift, unavailable, message="use object initializers instead")));
- (instancetype)initWithMessage:(NSString * _Nullable)message __attribute__((swift_name("init(message:)"))) __attribute__((objc_designated_initializer)) __attribute__((unavailable));
- (instancetype)initWithCause:(PPRKotlinThrowable * _Nullable)cause __attribute__((swift_name("init(cause:)"))) __attribute__((objc_designated_initializer)) __attribute__((unavailable));
- (instancetype)initWithMessage:(NSString * _Nullable)message cause:(PPRKotlinThrowable * _Nullable)cause __attribute__((swift_name("init(message:cause:)"))) __attribute__((objc_designated_initializer)) __attribute__((unavailable));
@end

__attribute__((swift_name("HostRequest")))
@protocol PPRHostRequest
@required
- (void)cancel __attribute__((swift_name("cancel()")));
@end

__attribute__((objc_subclassing_restricted))
__attribute__((swift_name("HostResponse")))
@interface PPRHostResponse : PPRBase
- (instancetype)initWithStatus:(int32_t)status body:(NSString * _Nullable)body __attribute__((swift_name("init(status:body:)"))) __attribute__((objc_designated_initializer));
- (PPRHostResponse *)doCopyStatus:(int32_t)status body:(NSString * _Nullable)body __attribute__((swift_name("doCopy(status:body:)")));
- (BOOL)isEqual:(id _Nullable)other __attribute__((swift_name("isEqual(_:)")));
- (NSUInteger)hash __attribute__((swift_name("hash()")));
- (NSString *)description __attribute__((swift_name("description()")));
@property (readonly) NSString * _Nullable body __attribute__((swift_name("body")));
@property (readonly) int32_t status __attribute__((swift_name("status")));
@end

__attribute__((swift_name("IosHostApi")))
@protocol PPRIosHostApi
@required

/** Gọi đúng một hàm của [completion] khi xong. Trả về handle để trang hủy request. */
- (id<PPRHostRequest>)sendMethod:(NSString *)method path:(NSString *)path body:(NSString * _Nullable)body completion:(PPRHostCompletion *)completion __attribute__((swift_name("send(method:path:body:completion:)")));
@end


/**
 * Màu của trang, do app chính đưa vào (docs/host-api.md, mục "Màu"). Mỗi giá trị là màu đặc `0xRRGGBB`; byte cao
 * hơn bị bỏ qua. App chính chịu trách nhiệm tương phản.
 */
__attribute__((objc_subclassing_restricted))
__attribute__((swift_name("RewardsPageColors")))
@interface PPRRewardsPageColors : PPRBase
- (instancetype)initWithBackground:(int32_t)background surface:(int32_t)surface inset:(int32_t)inset text:(int32_t)text muted:(int32_t)muted outline:(int32_t)outline accent:(int32_t)accent onAccent:(int32_t)onAccent container:(int32_t)container onContainer:(int32_t)onContainer gold:(int32_t)gold error:(int32_t)error __attribute__((swift_name("init(background:surface:inset:text:muted:outline:accent:onAccent:container:onContainer:gold:error:)"))) __attribute__((objc_designated_initializer));
- (PPRRewardsPageColors *)doCopyBackground:(int32_t)background surface:(int32_t)surface inset:(int32_t)inset text:(int32_t)text muted:(int32_t)muted outline:(int32_t)outline accent:(int32_t)accent onAccent:(int32_t)onAccent container:(int32_t)container onContainer:(int32_t)onContainer gold:(int32_t)gold error:(int32_t)error __attribute__((swift_name("doCopy(background:surface:inset:text:muted:outline:accent:onAccent:container:onContainer:gold:error:)")));

/**
 * Màu của trang, do app chính đưa vào (docs/host-api.md, mục "Màu"). Mỗi giá trị là màu đặc `0xRRGGBB`; byte cao
 * hơn bị bỏ qua. App chính chịu trách nhiệm tương phản.
 */
- (BOOL)isEqual:(id _Nullable)other __attribute__((swift_name("isEqual(_:)")));

/**
 * Màu của trang, do app chính đưa vào (docs/host-api.md, mục "Màu"). Mỗi giá trị là màu đặc `0xRRGGBB`; byte cao
 * hơn bị bỏ qua. App chính chịu trách nhiệm tương phản.
 */
- (NSUInteger)hash __attribute__((swift_name("hash()")));

/**
 * Màu của trang, do app chính đưa vào (docs/host-api.md, mục "Màu"). Mỗi giá trị là màu đặc `0xRRGGBB`; byte cao
 * hơn bị bỏ qua. App chính chịu trách nhiệm tương phản.
 */
- (NSString *)description __attribute__((swift_name("description()")));
@property (readonly) int32_t accent __attribute__((swift_name("accent")));
@property (readonly) int32_t background __attribute__((swift_name("background")));
@property (readonly) int32_t container __attribute__((swift_name("container")));
@property (readonly) int32_t error __attribute__((swift_name("error")));
@property (readonly) int32_t gold __attribute__((swift_name("gold")));
@property (readonly) int32_t inset __attribute__((swift_name("inset")));
@property (readonly) int32_t muted __attribute__((swift_name("muted")));
@property (readonly) int32_t onAccent __attribute__((swift_name("onAccent")));
@property (readonly) int32_t onContainer __attribute__((swift_name("onContainer")));
@property (readonly) int32_t outline __attribute__((swift_name("outline")));
@property (readonly) int32_t surface __attribute__((swift_name("surface")));
@property (readonly) int32_t text __attribute__((swift_name("text")));
@end

__attribute__((objc_subclassing_restricted))
__attribute__((swift_name("RewardsViewControllerKt")))
@interface PPRRewardsViewControllerKt : PPRBase

/**
 * Điểm vào cho app iOS. App chính đóng view controller khi nhận [HostCallbacks.onClose].
 * Info.plist của app phải có `CADisableMinimumFrameDurationOnPhone = true`.
 */
+ (UIViewController *)RewardsViewControllerHostApi:(id<PPRIosHostApi>)hostApi config:(PPRHostConfig *)config callbacks:(id<PPRHostCallbacks>)callbacks __attribute__((swift_name("RewardsViewController(hostApi:config:callbacks:)")));
@end

__attribute__((swift_name("KotlinRuntimeException")))
@interface PPRKotlinRuntimeException : PPRKotlinException
- (instancetype)init __attribute__((swift_name("init()"))) __attribute__((objc_designated_initializer));
+ (instancetype)new __attribute__((availability(swift, unavailable, message="use object initializers instead")));
- (instancetype)initWithMessage:(NSString * _Nullable)message __attribute__((swift_name("init(message:)"))) __attribute__((objc_designated_initializer));
- (instancetype)initWithCause:(PPRKotlinThrowable * _Nullable)cause __attribute__((swift_name("init(cause:)"))) __attribute__((objc_designated_initializer));
- (instancetype)initWithMessage:(NSString * _Nullable)message cause:(PPRKotlinThrowable * _Nullable)cause __attribute__((swift_name("init(message:cause:)"))) __attribute__((objc_designated_initializer));
@end

__attribute__((swift_name("KotlinIllegalStateException")))
@interface PPRKotlinIllegalStateException : PPRKotlinRuntimeException
- (instancetype)init __attribute__((swift_name("init()"))) __attribute__((objc_designated_initializer));
+ (instancetype)new __attribute__((availability(swift, unavailable, message="use object initializers instead")));
- (instancetype)initWithMessage:(NSString * _Nullable)message __attribute__((swift_name("init(message:)"))) __attribute__((objc_designated_initializer));
- (instancetype)initWithCause:(PPRKotlinThrowable * _Nullable)cause __attribute__((swift_name("init(cause:)"))) __attribute__((objc_designated_initializer));
- (instancetype)initWithMessage:(NSString * _Nullable)message cause:(PPRKotlinThrowable * _Nullable)cause __attribute__((swift_name("init(message:cause:)"))) __attribute__((objc_designated_initializer));
@end


/**
 * @note annotations
 *   kotlin.SinceKotlin(version="1.4")
*/
__attribute__((swift_name("KotlinCancellationException")))
@interface PPRKotlinCancellationException : PPRKotlinIllegalStateException
- (instancetype)init __attribute__((swift_name("init()"))) __attribute__((objc_designated_initializer));
+ (instancetype)new __attribute__((availability(swift, unavailable, message="use object initializers instead")));
- (instancetype)initWithMessage:(NSString * _Nullable)message __attribute__((swift_name("init(message:)"))) __attribute__((objc_designated_initializer));
- (instancetype)initWithCause:(PPRKotlinThrowable * _Nullable)cause __attribute__((swift_name("init(cause:)"))) __attribute__((objc_designated_initializer));
- (instancetype)initWithMessage:(NSString * _Nullable)message cause:(PPRKotlinThrowable * _Nullable)cause __attribute__((swift_name("init(message:cause:)"))) __attribute__((objc_designated_initializer));
@end

__attribute__((objc_subclassing_restricted))
__attribute__((swift_name("KotlinArray")))
@interface PPRKotlinArray<T> : PPRBase
+ (instancetype)arrayWithSize:(int32_t)size init:(T _Nullable (^)(PPRInt *))init __attribute__((swift_name("init(size:init:)")));
+ (instancetype)alloc __attribute__((unavailable));
+ (instancetype)allocWithZone:(struct _NSZone *)zone __attribute__((unavailable));
- (T _Nullable)getIndex:(int32_t)index __attribute__((swift_name("get(index:)")));
- (id<PPRKotlinIterator>)iterator __attribute__((swift_name("iterator()")));
- (void)setIndex:(int32_t)index value:(T _Nullable)value __attribute__((swift_name("set(index:value:)")));
@property (readonly) int32_t size __attribute__((swift_name("size")));
@end

__attribute__((swift_name("KotlinIterator")))
@protocol PPRKotlinIterator
@required
- (BOOL)hasNext __attribute__((swift_name("hasNext()")));
- (id _Nullable)next __attribute__((swift_name("next()")));
@end

#pragma pop_macro("_Nullable_result")
#pragma clang diagnostic pop
NS_ASSUME_NONNULL_END
