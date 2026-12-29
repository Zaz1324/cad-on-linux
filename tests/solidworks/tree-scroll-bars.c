/* A tree control with many items keeps its scroll bars right, and changing items is fast.
 * SOLIDWORKS sets the text of every component in its feature tree when one is added;
 * patches/wine/0901 stops Wine from drawing the scroll bars again for each of them.
 *
 *   x86_64-w64-mingw32-gcc -O2 -o tree-scroll-bars.exe tree-scroll-bars.c -lcomctl32 -lgdi32 -luser32
 */
#include <windows.h>
#include <commctrl.h>
#include <stdio.h>

#define ITEMS 600

static int failures;
static HWND tree;

static void check( BOOL ok, const char *what )
{
    printf( "%s  %s\n", ok ? "ok    " : "FAILED", what );
    if (!ok) failures++;
}

static SCROLLINFO bar( int which )
{
    SCROLLINFO si = {sizeof(si), SIF_ALL};
    GetScrollInfo( tree, which, &si );
    return si;
}

static HTREEITEM insert( const char *text )
{
    TVINSERTSTRUCTA item = {TVI_ROOT, TVI_LAST, {{TVIF_TEXT}}};
    item.item.pszText = (char *)text;
    return (HTREEITEM)SendMessageA( tree, TVM_INSERTITEMA, 0, (LPARAM)&item );
}

static void set_text( HTREEITEM handle, const char *text )
{
    TVITEMA item = {TVIF_TEXT, handle};
    item.pszText = (char *)text;
    SendMessageA( tree, TVM_SETITEMA, 0, (LPARAM)&item );
}

int main( void )
{
    const char *wide = "a much longer name that does not fit into the narrow tree at all, not even nearly";
    static HTREEITEM items[ITEMS];
    SCROLLINFO before, after;
    DWORD start, time;
    HWND top;
    RECT rect;

    InitCommonControls();
    top = CreateWindowA( "static", "", WS_POPUP | WS_VISIBLE, 60, 60, 260, 400, 0, 0, 0, 0 );
    tree = CreateWindowA( WC_TREEVIEWA, "", WS_CHILD | WS_VISIBLE | TVS_HASLINES, 0, 0, 260, 400, top, 0, 0, 0 );

    items[0] = insert( "part" );
    check( !(GetWindowLongA( tree, GWL_STYLE ) & (WS_VSCROLL | WS_HSCROLL)), "one item: no scroll bars" );
    for (int i = 1; i < ITEMS; i++) items[i] = insert( "part" );
    before = bar( SB_VERT );
    check( (GetWindowLongA( tree, GWL_STYLE ) & WS_VSCROLL) && before.nMax == ITEMS - 1, "vertical range covers every item" );

    set_text( items[5], wide );
    after = bar( SB_HORZ );
    check( (GetWindowLongA( tree, GWL_STYLE ) & WS_HSCROLL) && after.nMax >= (int)after.nPage, "a wide item adds the horizontal bar" );

    SendMessageA( tree, WM_HSCROLL, SB_PAGERIGHT, 0 );
    check( bar( SB_HORZ ).nPos > 0, "scrolling right moves the horizontal bar" );
    SendMessageA( tree, WM_HSCROLL, MAKEWPARAM( SB_THUMBPOSITION, 0 ), 0 );
    check( bar( SB_HORZ ).nPos == 0, "scrolling back moves it back" );

    SendMessageA( tree, TVM_ENSUREVISIBLE, 0, (LPARAM)items[ITEMS - 1] );
    after = bar( SB_VERT );
    check( after.nPos + (int)after.nPage >= ITEMS - 1, "showing the last item moves the vertical bar to the end" );
    for (int i = ITEMS / 2; i < ITEMS; i++) SendMessageA( tree, TVM_DELETEITEM, 0, (LPARAM)items[i] );
    check( bar( SB_VERT ).nMax == ITEMS / 2 - 1, "deleting items shortens the vertical range" );

    set_text( items[5], "part" );
    check( !(GetWindowLongA( tree, GWL_STYLE ) & WS_HSCROLL), "without the wide item the horizontal bar goes away" );

    set_text( items[5], wide );
    UpdateWindow( tree );
    start = GetTickCount();
    for (int n = 0; n < 4; n++) for (int i = 6; i < ITEMS / 2; i++) set_text( items[i], n & 1 ? "part" : "Part" );
    time = GetTickCount() - start;
    GetClientRect( tree, &rect );
    printf( "        %d changes of an item: %lu ms\n", 4 * (ITEMS / 2 - 6), time );
    printf( "%d failures\n", failures );
    return failures != 0;
}
