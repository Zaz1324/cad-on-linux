/* Swaps an OpenGL view in a child window 40 times and reads each picture back from the screen.
 * Black or old pictures mean that Wine copied the view before the driver had finished it, which is
 * what patches/wine/0900 repairs. Needs a visible desktop.
 *
 *   x86_64-w64-mingw32-gcc -O2 -o gl-child-window.exe gl-child-window.c -lopengl32 -lgdi32 -luser32
 *   wine gl-child-window.exe [1]        1: another child window overlaps the view
 */
#include <windows.h>
#include <GL/gl.h>
#include <stdio.h>
#include <stdlib.h>

#define FRAMES 40

static void pump( DWORD time )
{
    DWORD end = GetTickCount() + time;
    MSG msg;

    do
    {
        while (PeekMessageA( &msg, 0, 0, 0, PM_REMOVE )) DispatchMessageA( &msg );
        Sleep( 1 );
    } while ((int)(end - GetTickCount()) > 0);
}

int main( int argc, char **argv )
{
    PIXELFORMATDESCRIPTOR pfd = {sizeof(pfd), 1, PFD_DRAW_TO_WINDOW | PFD_SUPPORT_OPENGL | PFD_DOUBLEBUFFER, PFD_TYPE_RGBA, 32};
    WNDCLASSA class = {CS_OWNDC, DefWindowProcA, 0, 0, GetModuleHandleA( 0 ), 0, 0, 0, 0, "gl-child-window"};
    int black = 0, old = 0;
    HWND top, view;
    HDC hdc;

    RegisterClassA( &class );
    top = CreateWindowA( class.lpszClassName, "", WS_POPUP | WS_VISIBLE | WS_CLIPCHILDREN, 50, 50, 1500, 950, 0, 0, 0, 0 );
    view = CreateWindowA( class.lpszClassName, "", WS_CHILD | WS_VISIBLE | WS_CLIPSIBLINGS, 20, 20, 1400, 900, top, 0, 0, 0 );
    if (argc > 1 && atoi( argv[1] ))
    {
        HWND over = CreateWindowA( class.lpszClassName, "", WS_CHILD | WS_VISIBLE, 250, 20, 60, 60, top, 0, 0, 0 );
        SetWindowPos( over, HWND_TOP, 0, 0, 0, 0, SWP_NOMOVE | SWP_NOSIZE );
    }
    pump( 300 );

    hdc = GetDC( view );
    pfd.cDepthBits = 24;
    SetPixelFormat( hdc, ChoosePixelFormat( hdc, &pfd ), &pfd );
    wglMakeCurrent( hdc, wglCreateContext( hdc ) );

    for (int i = 1; i <= FRAMES; i++)
    {
        int want = i * 255 / 50;
        COLORREF color;
        HDC screen;

        glClearColor( i / 50.0f, 0.4f, 0, 1 );
        glClear( GL_COLOR_BUFFER_BIT );
        SwapBuffers( hdc );
        pump( 30 );

        screen = GetDC( 0 );
        color = GetPixel( screen, 100, 100 );
        ReleaseDC( 0, screen );
        if (!(color & 0xffffff)) black++;
        else if (abs( GetRValue( color ) - want ) > 2) old++;
    }

    printf( "%s: %d pictures, %d black, %d old\n", (const char *)glGetString( GL_RENDERER ), FRAMES, black, old );
    return black || old;
}
