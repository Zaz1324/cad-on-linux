/* Shows a local HTML page in the embedded Internet Explorer control, as SOLIDWORKS 2022 does for its
 * licence agreement and its Resources pane, and checks on the screen that something was drawn.
 * The page stays empty if the .htm file type is not registered (patches/solidworks/0003).
 *
 *   x86_64-w64-mingw32-gcc -O2 -o web-pane.exe web-pane.c -lole32 -lgdi32 -luser32
 *   wine web-pane.exe [file.htm]
 */
#include <windows.h>
#include <stdio.h>

#define WIDTH 460
#define HEIGHT 380

int main( int argc, char **argv )
{
    static const char page[] = "<html><body bgcolor='#2060a0'><h1>page</h1></body></html>";
    BOOL (WINAPI *init)(void) = (void *)GetProcAddress( LoadLibraryA( "atl.dll" ), "AtlAxWinInit" );
    char path[MAX_PATH], url[MAX_PATH + 10];
    DWORD end, written;
    BITMAPINFO info = {{sizeof(info.bmiHeader), WIDTH, HEIGHT, 1, 32}};
    DWORD *bits;
    int different = 0;
    HANDLE file;
    HWND hwnd;
    MSG msg;
    HDC hdc;

    if (argc > 1) lstrcpynA( path, argv[1], sizeof(path) );
    else
    {
        GetTempPathA( sizeof(path) - 20, path );
        lstrcatA( path, "web-pane-test.htm" );
        file = CreateFileA( path, GENERIC_WRITE, 0, NULL, CREATE_ALWAYS, 0, 0 );
        WriteFile( file, page, sizeof(page) - 1, &written, NULL );
        CloseHandle( file );
    }
    sprintf( url, "file://%s", path );

    OleInitialize( NULL );
    if (!init || !init()) { printf( "FAILED  atl.dll\n" ); return 1; }
    hwnd = CreateWindowA( "AtlAxWin", url, WS_POPUP | WS_VISIBLE, 80, 80, 500, 400, 0, 0, 0, 0 );
    for (end = GetTickCount() + 6000; (int)(end - GetTickCount()) > 0;)
    {
        if (PeekMessageA( &msg, 0, 0, 0, PM_REMOVE )) { TranslateMessage( &msg ); DispatchMessageA( &msg ); }
        else Sleep( 5 );
    }

    /* one copy of the screen, reading single points from it is slow */
    hdc = CreateCompatibleDC( 0 );
    SelectObject( hdc, CreateDIBSection( 0, &info, DIB_RGB_COLORS, (void **)&bits, 0, 0 ) );
    BitBlt( hdc, 0, 0, WIDTH, HEIGHT, GetDC( 0 ), 90, 90, SRCCOPY );
    GdiFlush();
    for (int i = 0; i < WIDTH * HEIGHT; i++) if ((bits[i] ^ bits[0]) & 0xffffff) different++;
    if (argc < 2) DeleteFileA( path );

    printf( "%s  background %06lx, %d other points, mshtml %s\n", different ? "ok    " : "FAILED",
            bits[0] & 0xffffff, different,
            GetModuleHandleA( "mshtml.dll" ) ? "loaded" : "not loaded" );
    fflush( stdout );
    TerminateProcess( GetCurrentProcess(), !different ); /* no need to wait for the browser to shut down */
}
