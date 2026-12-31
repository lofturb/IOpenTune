//
//  OTDiskBrowserViewController.h
//  OpenTune 9
//

#import <UIKit/UIKit.h>

@interface OTDiskBrowserViewController : UIViewController

@property (nonatomic, copy) NSString *playlistId;
// Carpeta inicial (por defecto /var/mobile/Media si existe).
@property (nonatomic, copy) NSString *initialDirectory;
// Se llama cuando se añaden archivos a la lista (antes de volver atrás).
@property (nonatomic, copy) void (^onItemsAdded)(NSInteger addedCount);
// Modo alternativo: elegir una carpeta para crear una lista nueva con su música.
@property (nonatomic, assign) BOOL picksFolderForNewPlaylist;
@property (nonatomic, copy) void (^onFolderChosen)(NSString *directory);

@end
