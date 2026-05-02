/*
 * Megaroids – High-Level Program Flow (Pseudocode)
 *
 * main()
 *     initialize:
 *         initgraf
 *         initfonts
 *         initwindows
 *         initmenus
 *         teinit
 *         initdialogs
 *         getpaintdoc
 *
 *     do (check menubar)
 *         dowindowstuff:
 *             initialize
 *             draw background
 *             set regions
 *             flush events
 *             setupmenus
 *             initcursor
 *             set rectangle
 *             set port
 *             expandpic
 *             update mywindow
 *
 *         if first invocation:
 *             initgamestuff:
 *                 expand_smalldef
 *                 expand_def
 *                 expand_bigdef
 *                 expand_ships
 *             unload(initgamestuff)
 *
 *     do (main event loop)
 *         switch based on event:
 *             inmenubar:   docommand
 *             systemclick: return event record
 *
 *         if return value == game:
 *             game:
 *                 check for primary screen
 *                 set free pointer lists
 *                 initialize score
 *                 position ship in center of screen
 *                 initialize counters
 *
 *                 do while (count OK and ships OK):
 *                     wait for start time
 *                     init_meteors
 *
 *                     erase_meteors
 *                     erase_fig (ship and alien ship)
 *                     erase_shots
 *                     erase_explosions
 *
 *                     draw_explosions
 *                     draw_meteors
 *
 *                     if (alien not present):
 *                         check for probability of occurrence
 *                         draw alien ship (random position)
 *                     else:
 *                         draw_aship or draw_little_ship
 *
 *                     check for hyperspace condition
 *                     if not hyperspace:
 *                         draw_ship
 *
 *                     draw_shots
 *
 *                     pause for vertical blanking interrupt
 *                     swap_screens
 *
 *                     if (ships OK):
 *                         decrement counter
 *                     else:
 *                         quit
 *
 *                     if sound needed:
 *                         start sound
 *
 *                     while (not pause):
 *                         get next event
 *
 *             quit:
 *                 close_sound()
 *                 check for new high score
 *                 flush events
 *
 * Notes:
 * - Rendering uses dual-screen "ping-pong" buffering to eliminate flicker.
 * - Game loop tightly couples physics, rendering, input, and sound timing.
 * - Vertical blank interrupt acts as the master timing mechanism.
 */
 
/*
 * Megaroids – Function Reference (from original source)
 *
 * Core Utilities
 * ------------------------------------------------------------------
 * abs(x)
 *     Return absolute value of x.
 *
 * random()
 *     Random number routine that does not require QuickDraw.
 *
 * rand(pcl)
 *     Random number function used by sound routines.
 *
 *
 * Meteor / Asteroid Management
 * ------------------------------------------------------------------
 * add_meteor(mptr, second)
 *     Add meteor to meteor list structure (used for splitting).
 *
 * init_meteors(num_bigs)
 *     Initialize meteor list structures.
 *
 * draw_meteors()
 *     Draw asteroids, move them, and handle their disposition
 *     and explosions.
 *
 * erase_meteors()
 *     Erase meteor figures.
 *
 *
 * Ship & Gameplay
 * ------------------------------------------------------------------
 * draw_ship()
 *     Draw player ship, process keyboard input, and update motion.
 *
 * no_room()
 *     Check for minimum clearance before placing spaceship.
 *
 *
 * Alien Ship
 * ------------------------------------------------------------------
 * draw_little_ship()
 *     Draw little alien ship and its attacking shots.
 *
 * (draw_ship also participates in combat interactions)
 *
 *
 * Shots & Collisions
 * ------------------------------------------------------------------
 * draw_shots()
 *     Draw shots from ship and move them across the screen.
 *
 * erase_shots()
 *     Erase shots.
 *
 * hit(x, y, alien_shot)
 *     Determine if a shot at (x,y) has hit anything.
 *
 *
 * Explosions
 * ------------------------------------------------------------------
 * start_explosion(x, y)
 *     Begin explosion at location (x,y).
 *
 * draw_explosions()
 *     Draw explosions.
 *
 * erase_explosions()
 *     Erase explosions.
 *
 *
 * Rendering / Graphics
 * ------------------------------------------------------------------
 * draw_fast(x, y, def)
 *     Draw medium-sized asteroid at (x,y).
 *
 * draw_fig(x, y, def, height)
 *     Draw figure using definition data at (x,y).
 *
 * draw_dot(x, y)
 *     Draw a single pixel ("dot") at (x,y).
 *
 * erase_dot(x, y)
 *     Erase a pixel at (x,y).
 *
 * erase_fig(x, y, height)
 *     Erase figure at (x,y); assumes 32-bit width.
 *
 * bigdraw_fast(x, y, def)
 *     Draw large asteroid.
 *
 * small_draw_fast(x, y, def)
 *     Draw small asteroid.
 *
 * biggerase_fig(x, y)
 *     Erase large asteroid.
 *
 * smallerase_fig(x, y)
 *     Erase small asteroid.
 *
 *
 * Bit / Pixel Manipulation
 * ------------------------------------------------------------------
 * get_bit(x, y, matrix)
 *     Get bit value from array of long words.
 *
 * set_bit(x, y, val, matrix)
 *     Set bit value in array of long words.
 *
 * shiftin
 *     Shift figure to create array of shifted versions.
 *
 * expand_def(orig, new, height, shiftin)
 *     Expand figure definition into shifted copies (<32 dots wide).
 *
 * expand_bigdef(orig, new, height)
 *     Expand large figure definitions.
 *
 * expand_smalldef(orig, new, height, shiftin)
 *     Expand small figure definitions.
 *
 * expand_ships()
 *     Generate 16 rotated ship positions from base definitions.
 *
 *
 * Screen / Double Buffering
 * ------------------------------------------------------------------
 * swap_screens()
 *     Swap video screens (double buffering).
 *
 * clear_screen()
 *     Clear both screens.
 *
 * expandpic()
 *     Expand MacPaint document buffer to alternate screen.
 *
 * updatewind(wp)
 *     Update primary screen with expanded MacPaint picture.
 *
 * getpaintdoc(filename)
 *     Load MacPaint document for title screen.
 *
 *
 * Sound
 * ------------------------------------------------------------------
 * init_sound()
 *     Initialize sound system.
 *
 * open_sound()
 *     Open sound routines.
 *
 * close_sound()
 *     Close sound routines.
 *
 * setasound(sound)
 *     Set first sound channel.
 *
 * setbsound(sound)
 *     Set second sound channel.
 *
 * do_sound()
 *     Generate sound.
 *
 *
 * UI / System Interaction
 * ------------------------------------------------------------------
 * dommand(themenu, theitem)
 *     Scan and process menu bar event.
 *
 * dowindowstuff()
 *     Initialize windows and main event loop environment.
 *
 * setupmenus()
 *     Establish menu bar.
 *
 * put_text(which)
 *     Display introductory or informational text.
 *
 *
 * Game Initialization / Control
 * ------------------------------------------------------------------
 * initgamestuff()
 *     Expand picture definitions and shadow masks for asteroids
 *     and ships.
 *
 * game()
 *     Central game routine.
 *
 * main()
 *     Program entry point.
 *
 *
 * Miscellaneous
 * ------------------------------------------------------------------
 * add_to_score(val, pos)
 *     Update player score.
 *
 * draw_score()
 *     Update score and number of ships remaining.
 *
 * shot_angle(x, y)
 *     Determine firing angle between alien ship and player ship.
 *
 * unpackbits(srcptr, destptr, count)
 *     Interface to Macintosh ROM routine (not in Megamax library).
 *
 */
 
/* Main program segment */
/*
 * Megaroids for the Macintosh is supplied courtesy of
 * Megamax, Inc. It was written by Mike Bunnell and Mitch
 * Bunnell, 1985.
 */

#include <qd.h>
#include <qdvars.h>
#include <win.h>
#include <menu.h>
#include <event.h>
#include <dialog.h>

#define LASTMENU       6
#define APPLEMENU      1
#define FILEMENU       256
#define STARTMENU      2
#define INFOMENU       3
#define HISCOREMENU    4
#define SCOREMENU      5
#define CURPAGEOPTION  0x936

#define NULL  0L
#define TRUE  1
#define FALSE 0

#define SCORE_DIGITS 6

extern int hiscore[SCORE_DIGITS];

char score_string[SCORE_DIGITS + 1];

MenuHandle mymenus[LASTMENU + 1];

Rect screenrect, dragrect, prect;

Boolean doneflag, temp;

EventRecord myevent;

/* ------------------------------------------------------------------ */

int code, refnum;

WindowRecord wrecord;
WindowPtr mywindow;
WindowPtr whichwindow;

int themenu, theitem;

char *progname = "megaroids";

#define SCREEN1 0x7a700
#define SCREEN2 0x72700

#define O_RDONLY 1
#define O_RDWR   3
#define O_BINARY 8192

#define MAXSIZE 10000

/* ------------------------------------------------------------------ */

char *free_info[] = {
    "This program is free.",
    "",
    "You may make as many copies as you like.",
    "",
    "It is not for resale",
    NULL
};

char *Megamax_info[] = {
    "The Megamax C compiler is full K & R + common extensions",
    "Its features include:",
    " full floating point, one pass compilation, optimized for",
    " 68000, smart linker (only loads library routines called)",
    " librarian, dynamic overlays, creates stand alone MAC",
    " applications, in-line assembly language, batch facility,",
    " nothing left to buy, no license fees.",
    "",
    "All for only 299.95 (ed. and quantity discounts available)",
    "Megamax, Inc., P. O. Box 851521, Richardson, TX 75085-1521",
    "Phone: (214) 987-4931 Dealer inquiries welcome.",
    NULL
};

char *source_info[] = {
    "",
    "A commented source code listing (bound hardcopy listing)",
    "identical to this chapter is also available for $25 from:",
    "",
    "Megamax Inc.",
    "P. O. Box 31294",
    "Dallas, TX 75231-0294",
    NULL
};

/* ------------------------------------------------------------------ */
/* Interface to Macintosh Toolbox ROM routine */

unpackbits(srcptr, destptr, count)
char **srcptr, **destptr;
int count;
{
    asm {
        move.l  srcptr(A6), -(A7)
        move.l  destptr(A6), -(A7)
        move.l  count(A6),  -(A7)
        dc.w    0xa8d0
    }
}

/* ------------------------------------------------------------------ */

char *inbuf;
char destbuf[72];
BitMap srcbitmap;

#define START 116
#define LEFT  5

/* ------------------------------------------------------------------ */
/* Read high score + MacPaint title screen */

getpaintdoc(filename)
char *filename;
{
    int f, i;

    inbuf = (char *)(SCREEN2 + 21888);  /* space between screens */

    f = open(filename, O_RDONLY | O_BINARY);

    if (f != -1) {
        read(f, score_string, SCORE_DIGITS);
        score_string[SCORE_DIGITS] = 0;

        for (i = 0; i < SCORE_DIGITS; i++)
            hiscore[i] = score_string[SCORE_DIGITS - 1 - i] - '0';

        read(f, inbuf, 512 - SCORE_DIGITS); /* skip header */
        read(f, inbuf, MAXSIZE);            /* rest of file */

        close(f);

        srcbitmap.baseAddr = (Ptr)SCREEN2;
        srcbitmap.rowBytes = 64;
        srcbitmap.bounds.top    = 0;
        srcbitmap.bounds.left   = 0;
        srcbitmap.bounds.bottom = 342;
        srcbitmap.bounds.right  = 512;
    }
}

/* ------------------------------------------------------------------ */
/* Expand MacPaint data to screen */

expandpic()
{
    char *screenptr, *dptr, *sptr;
    int i, j;

    sptr = inbuf;
    screenptr = (char *)SCREEN2;

    for (i = 0; i < 342 + START; i++) {
        dptr = destbuf;

        unpackbits(&sptr, &dptr, 72);

        if (i >= START) {
            for (j = 0; j < 64; j++)
                *screenptr++ = destbuf[j + LEFT];
        }
    }
}

/* ------------------------------------------------------------------ */

put_text(which)
int which;
{
    char **p;
    int y;

    if (which == 1)
        p = free_info;
    else if (which == 2)
        p = Megamax_info;
    else
        p = source_info;

    y = 16;

    while (*p) {
        MoveTo(2, y);
        DrawString(*p);
        y += 16;
        p++;
    }
}

/* ------------------------------------------------------------------ */

updatewind(wp)
WindowPtr wp;
{
    CopyBits(&srcbitmap,
             &wp->portBits,
             &wp->portRect,
             &wp->portRect,
             srcCopy,
             NULL);
}

/* ------------------------------------------------------------------ */

setupmenus()
{
    int i;
    char appletitle[2];

    appletitle[0] = appleSymbol;
    appletitle[1] = 0;

    mymenus[1] = NewMenu(APPLEMENU, appletitle);
    AddResMenu(mymenus[1], "DRVR");

    mymenus[2] = NewMenu(FILEMENU, "File");
    AppendMenu(mymenus[2], "Quit");

    mymenus[3] = NewMenu(STARTMENU, "Start");
    AppendMenu(mymenus[3], "1 Game;3 Games");

    mymenus[4] = NewMenu(INFOMENU, "Info");
    AppendMenu(mymenus[4], "Free;Megamax C;Source Code");

    mymenus[5] = NewMenu(HISCOREMENU, "High Score");
    AppendMenu(mymenus[5], "Clear High Score");

    mymenus[6] = NewMenu(SCOREMENU, score_string);

    for (i = 1; i <= LASTMENU; i++)
        InsertMenu(mymenus[i], 0);

    DrawMenuBar();
}

/* ------------------------------------------------------------------ */

docommand(themenu, theitem)
int themenu, theitem;
{
    char name[256];
    int i, item = 0;
    DialogPtr dp;

    switch (themenu) {

    case APPLEMENU:
        GetItem(mymenus[1], theitem, name);
        refnum = OpenDeskAcc(name);
        break;

    case FILEMENU:
        doneflag = 1;
        break;

    case STARTMENU:
        if (theitem == 1) doneflag = 2;
        if (theitem == 2) doneflag = 3;
        break;

    case INFOMENU:
        dp = GetNewDialog(100, NULL, (WindowPtr)-1);
        SetPort(dp);

        put_text(theitem);

        do {
            SystemTask();
            GetNextEvent(everyEvent, &myevent);

            if (myevent.what == updateEvt)
                put_text(theitem);

            ModalDialog(NULL, &item);

        } while (item != 1);

        DisposDialog(dp);
        break;

    case HISCOREMENU:
        for (i = 0; i < SCORE_DIGITS; i++) {
            hiscore[i] = 0;
            score_string[i] = '0';
        }

        DeleteMenu(SCOREMENU);
        DisposeMenu(mymenus[6]);

        mymenus[6] = NewMenu(SCOREMENU, score_string);
        InsertMenu(mymenus[6], 0);

        DrawMenuBar();
        break;
    }

    HiliteMenu(0);
}

/* ------------------------------------------------------------------ */

dowindowstuff()
{
    static int first = TRUE;

    GrafPtr wmgrport;
    EventRecord tempevent;

    GetWMgrPort(&wmgrport);

    SetPort(wmgrport);
    FillRgn(*(Handle *)0x9eeL, *(Handle *)0xa3cL);

    FlushEvents(everyEvent, 0);

    setupmenus();
    InitCursor();

    SetRect(&screenrect, 4, 24, 508, 338);

    doneflag = 0;

    mywindow = NewWindow(&wrecord, &screenrect,
                         "Megaroids", 1, 3,
                         (WindowPtr)-1, TRUE, 0);

    SetPort(mywindow);

    expandpic();
    updatewind(mywindow);

    if (first) {
        initgamestuff();
        UnloadSeg(initgamestuff);
    }

    first = FALSE;

    do {
        SystemTask();
        temp = GetNextEvent(everyEvent, &myevent);

        switch (myevent.what) {

        case mouseDown:
            code = FindWindow(myevent.where, &whichwindow);

            switch (code) {
            case inMenuBar:
                docommand(MenuSelect(myevent.where));
                break;

            case inSysWindow:
                SystemClick(&myevent, whichwindow);
                break;
            }
            break;

        case updateEvt:
            SetPort(mywindow);
            BeginUpdate(mywindow);
            updatewind(mywindow);
            EndUpdate(mywindow);
            break;
        }

    } while (doneflag == 0);

    return doneflag;
}

/* ------------------------------------------------------------------ */

main()
{
    int retval, i;
    int f;
    long stackbase;

    struct {
        char *pgname;
        int pageoption;
    } launchrec;

    launchrec.pgname = progname;
    launchrec.pageoption = -1;

    if (*((int *)CURPAGEOPTION) >= 0)
        Launch(&launchrec);

    asm {
        move.l 2312, stackbase(A6)
    }

    SetApplLimit(stackbase - 3096);

    InitGraf(&thePort);
    InitFonts();
    InitWindows();
    InitMenus();
    TEInit();
    InitDialogs(NULL);

    getpaintdoc(progname);

    do {
        retval = dowindowstuff();

        CloseWindow(mywindow);

        for (i = 1; i <= LASTMENU; i++)
            DisposeMenu(mymenus[i]);

        if (retval != 1) {
            if (retval == 2)
                game();
            else
                for (i = 0; i < 3; i++)
                    game();

            for (i = 0; i < SCORE_DIGITS; i++)
                score_string[SCORE_DIGITS - 1 - i] =
                    hiscore[i] + '0';

            UnloadSeg(game);
        }

    } while (retval != 1);

    f = open(progname, O_RDWR | O_BINARY);

    if (f != -1) {
        lseek(f, 0L, 0);
        write(f, score_string, SCORE_DIGITS);
        close(f);
    }

    DisposPtr(inbuf);
}

/* Game overlay segment */
/*  This is the main part of the game itself.
    All of the game is in a different code segment called
    game so that on a 128k Mac there is room if a person
    wants to use a desk accessory. There is not that much
    room left on a 128k Mac when using both screens.  */

overlay "game"

#include <event.h>

/* Locations of the video primary and secondary screens.
   Note that on a 128k Mac these are actually aliases
   for 0x1a700 and 0x12700  */
#define SCREEN1 0x7a700
#define SCREEN2 0x72700
#define SHEIGHT 29   /* height of player's ship in pixels */
#define SCENTER 14
/* x and y coordinates of center of ship */
#define NUMSHOTS 5   /* total number of shots allowed */
#define NUMDOTS 5    /* number of dots in an explosion */
#define NUMEXPLOSIONS 4
/* max number of simultaneous explosions */
#define NUMFRAMES 4  /* number of frames in an explosion */
#define SHOT_LIFE 320/6   /* shot duration in 1/60 sec */
#define SMALLHEIGHT 11
/* height of small asteroid in pixels */
#define MEDHEIGHT 22  /* height of medium asteroid */
#define BIGHEIGHT 41  /* height of large asteroid */
#define N 30
/* maximum number of asteroid records */
#define TRUE 1
#define FALSE 0
#define NULL 0L
#define SCORE_DIGITS 6  /* number of digits in the score */
/* Note:  all time measurements in 1/60th of a second
   increments*/
#define DONE_TIME 300
/* pause after last ship before returning */
#define HYPER_TIME 60
/* time before returning from hyperspace */
#define DEAD_TIME 180 /* time before starting a new ship */
#define START_TIME 120 /* time before doing anything */
#define START_BIGS 4  /* initial number of large asteroids */
#define MAX_BIGS 6    /* maximum number of large asteroids */
#define MIN_ROOM 60
/* minimum clearance at middle of screen */
#define START_SHIPS 3 /* initial number of ships */
#define CENTERX (512/2 - SCENTER)
/* initial location of ship */
#define CENTERY (342/2 - SCENTER)
#define ALIEN_TIME (20*60)  /* time till next alien time */

#define FAST_BUMP (10*60)   /* time in 1/3rd second */
#define ASHEIGHT 18 /* height of big alien ship */
#define ASWIDTH 30  /* width of big alien ship */
#define LASHEIGHT 10 /* height of little alien ship */
#define LASWIDTH 14  /* width of little alien ship */
/* These are the external declarations of the figure
   definition arrays used in both drawing & initialization
   routines  */
extern int ships[16][16*4];
extern int f1ships[16][16*4];
extern int f2ships[16][16*4];
extern int small_meteor[];
extern int medium_meteor[];
extern int big_meteor[];
extern int small_shadowmask[];
extern int medium_shadowmask[];
extern int big_shadowmask[];
extern short digits[];
extern long alien[];
extern long small_alien[];
/* external variables used in sound routines */
extern int wsound;   /* current sound */
extern int running;
/* TRUE if a sound is currently playing */
int startsound;
/* if TRUE call sound routine this cycle */
/* These are the definitions for the different sounds that
   are available from the sound routines. The higher the
   number, the higher the priority. In other words,
   BSAUCER_SOUND (big saucer sound) cannot be interrupted
   by the explosion sound but it can interrupt the
   explosion sound and the shot sound */
#define LBUMP_SOUND 0
#define HBUMP_SOUND 1
#define EXPL_SOUND 3
#define BSAUCER_SOUND 4
#define LSAUCER_SOUND 5
#define SHOT_SOUND 2
#define NEWSHIP_SOUND 6
/* chscrn contains the address of the VIA port used to
   change between the primary and secondary screens */
char *chscrn = (char *) 0xeffffe;
/* front_screen will contain the address of the graphic
   screen currently visible. The back_screen will contain
   the other screen. Note: information is always drawn on
   the back screen. */
char *front_screen, *back_screen;
int primary_screen;
/* used to toggle between screens */
long shipx, shipy;   /* location of ship *256 */
int intshipx, intshipy;   /* location of ship in pixels */
int oldshipx, oldshipy;   /* last location in pixels */
int rot_pos;
/* current rotated position of ship (0-15) */
int shipxv, shipyv;   /* x and y velocity of ship */
int score[SCORE_DIGITS];
/* each digit occupies one word */
int hiscore[SCORE_DIGITS];
int hyper_count;
/* time until return from hyperspace */
int done_count;   /* time until return from game */
int start_count;  /* time until start of game */
int num_ships;    /* number of ships left */
int hx, hy;       /* location to hyperspace to */
int dead;         /* true if ship just destroyed */
int ashipx, ashipy;  /* location of alien ship */
int oldashipx, oldashipy; /* last location of alien ship */
int ashipxv;      /* velocity of alien ship */
int a_count;
/* amount of time until next alien ship */
int aship_dead;
/* set true if alien ship gets hit */
int safe;
/* ship allowed to start out safely */
int little_ship;
/* if true little alien ship appears;
/* if false a large alien ship appears */
int aship_counter;   /* y location of alien ship */
/* x (and y off 90 degrees) acceleration provided by
   thrusting */
int addx[16] = {0, 6, 11, 15, 16, 15, 11, 6, 0,
               -6, -11, -15, -16, -15, -11, -6};

/* x velocities (and y off 90 degrees) given to shots
   when fired */
int shotaddx[16] = {0, 2, 3, 5, 5, 5, 3, 2, 0,
                   -2, -3, -5, -5, -5, -3, -2};

/* Location relative to top left-hand corner of the ship
   of the three corners of the ship. These points are used
   to see if the ship has run into something. */
int check1x[16] = {0+15, 2+15, 5+15, 8+15, 9+15, 8+15, 5+15,
                   2+15, 0+15, -2+15, -5+15, -8+15, -9+15,
                   -8+15, -5+15, -2+15};
int check2x[16] = {-3+15, -6+15, -5+15, -5+15, -3+15, -1+15,
                   0+15, 3+15, 3+15, 6+15, 5+15, 5+15,
                   3+15, 1+15, 0+15, -3+15};
int check3x[16] = {3+15, 3+15, 0+15, -1+15, -3+15, -5+15,
                   -5+15, -6+15, -3+15, -3+15, 0+15, 1+15,
                   3+15, 5+15, 5+15, 6+15};

/* blank space used instead of leading zeros on number of
   ships */
int blank[] = {0xffff, 0xffff, 0xffff, 0xffff, 0xffff};
/* structure used in link list of asteroids */
struct mrec {
    int x, y;
    int life_count;
    int oldx, oldy;
    int addx, addy;
    int height;
    struct mrec *next;
} meteor[N];
typedef struct mrec *metptr;
metptr first, freeptr;
/* first points to start of asteroid list */
/* freeptr is used to allocate asteroid structs */
/* shifted definitions of 3 types of asteroids */
long small_mdefs[(4*SMALLHEIGHT*4)*2];
long medium_mdefs[(6*(MEDHEIGHT*4)*2)];
long big_mdefs[(8*BIGHEIGHT*4)*2];

/* This is an array of dot locations for the explosions */
struct dotrec {
    int x;
    int y;
} dots[NUMDOTS*(NUMFRAMES+1)] = {
{0,-5}, {5,0}, {3,4}, {-5,6}, {-6,-3},
{0,-10}, {10,0}, {6,8}, {-10,12}, {-12,-6},
{0,-15}, {15,0}, {9,12}, {-15,18}, {-18,-9},
{0,-20}, {20,0}, {12,16}, {-20,24}, {-24,-12},
{0,-25}, {25,0}, {15,20}, {-25,30}, {-30,-15},
};

struct shotrec {   /* array of shot structures */
    int x, y;
    int life_count;
    int oldx, oldy;
    int addx, addy;
} shot[NUMSHOTS+1];

struct exprec {   /* array of explosion structures */
    int x, y;
    int life_count;
    struct dotrec *fig, *last_fig;
} explosion[NUMEXPLOSIONS];
typedef struct exprec *expptr;

init_meteors(num_bigs)
{
    register metptr mptr;
    metptr temp;
    register int i;
    while (first) {
        /* get rid of any meteors still in list */
        temp = first -> next;
        first->next = freeptr;
        freeptr = first;
        first = temp;
    }
    for (i = 0; i <= num_bigs; i++) {
        mptr = freeptr;
        /* take meteor off freeptr list */
        freeptr = mptr->next;   /* and add it to active list */
        mptr->next=first;
        first = mptr;
        if (random() & 8) {
            /* initials the number of large */
            mptr->x=random() & 511;
            /* asteroids required around */
            if (random() & 4)
                /* the edge of the screen */
                mptr->y = 341;
            else
                mptr->y = -BIGHEIGHT + 1;
        }
        else {
            mptr->y=random() % 342;
            if (random() & 4)
                mptr->x = 511;
            else
                mptr->x = -BIGHEIGHT + 1;
        }
        mptr->addx=(random() & 1) - 1;
        mptr->addx += mptr->addx >= 0;
        mptr->addy = (random() & 1) - 1;
        mptr->addy += mptr->addy >= 0;
        mptr->life_count = 5;
        mptr->height = BIGHEIGHT;
    }
}

clear_screen() /* clears both screens */
{
    register long *screenloc1, *screenloc2;
    register int counter;
    screenloc1 = (long *) SCREEN1;
    screenloc2 = (long *) SCREEN2;
    counter = 21888/4;
    do {
        *screenloc2++ = *screenloc1++ = ~0;
    } while (--counter);
}

swap_screens()
{
    primary_screen = !primary_screen;
    if (primary_screen) {
        front_screen = (char *) SCREEN1;
        back_screen = (char *) SCREEN2;
        *chscrn |= 64;
    }
    else {
        front_screen = (char *) SCREEN2;
        back_screen = (char *) SCREEN1;
        *chscrn &= ~64;
    }
}

/* random number routine - does not require Quickdraw to be used */
int random()
{
    static long seed = 5671378192;
    long tickcount();
    seed = (seed << 3) ^ (seed >> 2) ^ tickcount();
    return seed;
}

erase_meteors()
{
    register struct mrec *mptr;
    mptr = first;
    while (mptr) {
        if (mptr->life_count <= 3) {
            if (mptr->height == BIGHEIGHT)
                bigerase_fig(mptr->oldx, mptr->oldy);
            else if (mptr->height == SMALLHEIGHT)
                smallerase_fig(mptr->oldx, mptr->oldy);
            else
                erase_fig(mptr->oldx, mptr->oldy,
                    mptr->height);
        }
        mptr = mptr->next;
    }
}

add_meteor(mptr, second)
register struct mrec *mptr;
{
    register struct mrec *mptr2;
    static int ax, ay;
    int temp;
    mptr2 = freeptr;
    /* get a record of the freeptr list */
    freeptr = mptr2->next;
    mptr2->next = mptr->next;
    /* add the record to the active list */
    mptr->next = mptr2;
    if (mptr->height == MEDHEIGHT)
        mptr2->height = SMALLHEIGHT;
    else
        mptr2->height = MEDHEIGHT;
    if (second && ax != ay) {
        temp = ax;
        ax = ay;
        ay = temp;
    }
    else {
        ax = ((random() & 32767 % 3) -1;
        ay = ((random() & 32767 % 3) -1;
    }
    mptr2->addx=mptr->addx + ax;
    if (mptr2->addx == 0)
        /* make sure velocity is not zero */
        mptr2->addx = mptr->addx;
        /* in either x or y direction */
    mptr2->addy=mptr->addy + ay;
    if (mptr2->addy == 0)
        mptr2->addy = mptr->addy;
    mptr2->x = mptr->x + mptr2->height +
        (mptr-> addx <<1 + second);
    mptr2->y = mptr->y + mptr2->height +
        (mptr-> addy <<(2 - second));
    mptr2->life_count = 5;
}

/* Check to see if the shot at location x,y has hit
   anything. If alien_shot == TRUE then check player's
   ship also. */
int hit(x, y, alien_shot)
register int x, y;
int alien_shot;
{
    register metptr mptr;
    mptr = first; /* check asteroids */
    while (mptr) {
        if (mptr->x <= x && mptr->x + mptr->height >= x &&
            mptr->y <= y && mptr->y + mptr->height >= y) {
            mptr->life_count=2;
            return TRUE;
        }
        mptr = mptr->next;
    }
    if (alien_shot) {
        if (intshipx + (SCENTER-10) <= x && intshipx
            +(SCENTER+10) >= x &&
            intshipy + (SCENTER-10) <= y && intshipy
            +(SCENTER+10) >= y) {
            dead = TRUE;
            return TRUE;
        }
        return TRUE;
    }
    else {
        if (little_ship) {
            if (!a_count && ashipx <= x && ashipx +
                LASWIDTH >= x &&
                ashipy <= y && ashipy + LASHEIGHT >= y) {
                aship_dead = TRUE;
                add_to_score (5, 2);
                add_to_score (1, 3);
                return TRUE;
            }
        }
        else {
            if (!a_count && ashipx <= x && ashipx +
                ASWIDTH >= x &&
                ashipy <= y && ashipy + ASHEIGHT >= y) {
                aship_dead = TRUE;
                add_to_score (5, 2);
                return TRUE;
            }
        }
    }
    return FALSE;
}

int abs(x) /* absolute value */

int x;
{
    x > 0 ? x : -x;
}

/*
    return TRUE if there is an asteroid less than MIN_ROOM
    from where the ship is going to appear.
*/
int no_room()
{
    register metptr mptr;
    mptr = first;
    while (mptr) {
        if (abs(mptr->x - hx) < MIN_ROOM &&
            abs(mptr->y - hy) < MIN_ROOM)
            return TRUE;
        mptr = mptr->next;
    }
    return FALSE;
}

/* This routine draws the asteroids, moves them and
   manages their presence on the screen. This routine also
   draws their explosions and has the task of starting new
   asteroids. */
draw_meteors()
{
    register metptr mptr;
    metptr last_mptr;
    register int j;
    int farx, fary;
    int half_height;
    mptr = first;
    while (mptr) {
        mptr->oldx=mptr->x;
        mptr->oldy=mptr->y;
        if (!a_count) {
            /* check to see if alien runs into asteroid */
            if (little_ship) {
                if (mptr->x - ashipx < LASWIDTH
                    && ashipx - mptr->x < mptr->height
                    && mptr->y - ashipy < LASHEIGHT
                    && ashipy - mptr->y < mptr->height) {
                    aship_dead = TRUE;
                    mptr->life_count = 2;
                    /* will die in two cycles */
                }
            }
            else {
                if (mptr->x - ashipx < ASWIDTH
                    && ashipx - mptr->x < mptr->height
                    && mptr->y - ashipy < ASHEIGHT
                    && ashipy - mptr->y < mptr->height) {
                    aship_dead = TRUE;
                    mptr->life_count = 2;
                    /* will die in two cycles */
                }
            }
        }
        mptr->life_count--;
        if (mptr->life_count == 0) { /* asteroid is dead */
            if (mptr->height != SMALLHEIGHT) {
                if (mptr->height !=BIGHEIGHT) {
                    start_explosion (mptr->x + BIGHEIGHT/2,
                                     mptr->y + BIGHEIGHT/2);
                    add_to_score(2,1); /* add 20 to score */
                }
                else {
                    start_explosion (mptr->x + MEDHEIGHT/2,
                                     mptr->y + MEDHEIGHT/2);
                    add_to_score (6,1);
                    /* add 60 to score */
                }
                add_meteor (mptr, 0);
                add_meteor (mptr, 1);
            }
            else {
                start_explosion (mptr->x + SMALLHEIGHT/2,
                                 mptr->y + SMALLHEIGHT/2);
                add_to_score (2,2); /* add 200 to score */
            }
            if (mptr == first) { /* remove meteor record */
                first = mptr->next;
                mptr->next = freeptr;
                freeptr = mptr;
                mptr = NULL;
            }
            else {
                last_mptr->next = mptr->next;
                mptr->next = freeptr;
                freeptr = mptr;
                mptr = last_mptr;
            }
        }
        else if (mptr->life_count > 1) {
            if (mptr->life_count == 2)
                /*don't let asteroid go away */
                mptr->life_count++;
                /*unless it was killed */
            mptr->x += mptr->addx;
            /* move asteroid to next location */
            mptr->y += mptr->addy;
            if (mptr->x >= 512)
                mptr->x = 1-mptr->height;
            else if (mptr->x <= -mptr->height)
                mptr->x = 341;
            if (mptr->y >= 342)
                mptr->y = 1-mptr->height;
            else if (mptr->y <= -mptr->height)
                mptr->x = 341;
            if (mptr->height == BIGHEIGHT)
                /*draw asteroid on screen */
                bigdraw_fast(mptr->x, mptr->y, big_mdefs);
            else if (mptr->height == SMALLHEIGHT)
                smalldraw_fast(mptr->x, mptr->y,
                               small_mdefs);
            else
                draw_fast(mptr->x, mptr->y,
                          medium_mdefs);
        }
        last_mptr = mptr;
        /* get last_mptr for deletion purposes */
        if (mptr) /* go to next asteroid */
            mptr = mptr->next;
        else
            mptr = first;
    }
}

erase_shots()
{
    register struct shortrec *sptr;
    register int i;
    i = NUMSHOTS + 1;
    sptr = shot;
    do {
        if (sptr->life_count)
            erase_dot(sptr->oldx, sptr->oldy);
        sptr++;
    } while (--i);
}

int erase_explosions()
{
    register expptr, eptr;
    register struct dotrec *dptr;
    register int i, j;
    i = NUMEXPLOSIONS;
    eptr = explosion;
    do {
        if (eptr->life_count){
            dptr = eptr->last_fig;
            j = NUMDOTS;
            do {
                erase_dot(eptr->x + dptr->x, eptr->y +
                    dptr->y);
                dptr++;
            } while (--j);
        }
        eptr++;
    } while (--i);
}

draw_shots() /* draw shots and move them */
{
    register struct shortrec *sptr;
    register int i;
    sptr=shot;
    i = NUMSHOTS+1;
    do {
        sptr->oldx = sptr->x;
        sptr->oldy = sptr->y;
        if (sptr->life_count && --sptr->life_count > 1) {
            sptr->x += sptr->addx;
            sptr->x &= 511;
            sptr->y += sptr->addy;
            if (sptr->y >= 342)
                sptr->y = 0;
            else if (sptr->y < 0)
                sptr->y = 340;
            /* if shot hit something then the shot goes
               away too */
            /* shot is drawn by check_dot too */
            /* (check_dot(sptr->x, sptr->y, TRUE) != ~0) { */
                if (hit (sptr->x, sptr->y, i == 1))
                    sptr->life_count = 2;
        }
        sptr++;
    } while (--i);
}

draw_explosions()
{
    register expptr, eptr;
    register struct dotrec *dptr;
    register int i, j;
    static odd;
    i = NUMEXPLOSIONS;
    eptr = explosion;
    odd++;
    do {
        if (eptr->life_count) {
            eptr->last_fig = eptr->fig;
            if (odd & 1) {
                eptr->life_count--;
                eptr->fig += NUMDOTS;
            }
            if (eptr->life_count > 1) {
                dptr = eptr->fig;
                j = NUMDOTS;
                do {
                    draw_dot (eptr->x + dptr->x, eptr->y +
                        dptr->y);
                } while (--j);
            }
        }
        eptr++
    } while (--i);
}

start_explosion (x,y);

int x, y;
{
    register int i;
    register expptr eptr;
    setasound(EXPL_SOUND);
    if (hyper_count)   /* your ship is dead */
        i = NUMEXPLOSIONS;
        /* all possible explosions can be used */
    else
        i = 2;
        /* only two simultaneous explosions otherwise */
    eptr = explosion;
    /* because not enough time for more */
    while (eptr->life_count && --i) {
        eptr++;
    }
    if (!eptr->life_count) {
        eptr->x = x;
        eptr->y = y;
        eptr->life_count = NUMFRAMES + 2;
        eptr->last_fig = eptr->fig = dots;
    }
}


/*  This routine draws the player's ship in the correct
    rotation and with the correct characteristics (e.g.
    flame). It also checks the keyboard and changes ship
    behavior accordingly and moves the ship too. It also
    handles the condition of the ship running into an
    asteroid. All in all, a busy little C function!  */

draw_ship()
{
    register struct shortrec *sptr;
    register int i, j;
    int *ship_fig;
    static int flamecount;
    long key;
    static int slow_rotate;
    static int slow_flame;
    static int key_down;
    int rot_posy;
    oldshipx = intshipx;   /* used for erasing purposes */

    oldshipy = intshipy;
    key = *((long *) 370);
    if (key & 0xc000) {
        slow_rotate++;
        if (key & 0x4000) {      /* rotate left (the z key) */
            if (!(slow_rotate & 3))
                rot_pos = (rot_pos-1) & 15;
        }
        else
            /* rotate right (the x key) */
            if (!(slow_rotate & 3))
                rot_pos = (rot_pos+1) & 15;
    }
    else
        slow_rotate = 0;
    rot_posy = (rot_pos - 4) & 15;
    key = *((long *) 374);
    if (key & 0x10) {     /* thrust (the ? key) */
        shipxv += addx[rot_pos];
        shipyv += addx[rot_pos];
        if (slow_flame < 2)
            ship_fig = f1ships[rot_pos];
        else
            ship_fig = f2ships[rot_pos];
        if (slow_flame++ >= 4)
            slow_flame = 0;
    }
    else {
        ship_fig = ships[rot_pos];
        slow_flame = 0;
    }
    shipxv -= shipxv>>7;   /* friction effects */
    shipyv -= shipyv>>7;
    shipx += shipxv;       /* move ship */
    shipy += shipyv;
    i = shipx>>8;
    /* i and j contain ship position in screen */
    j = shipy>>8;          /* coordinates */
    if (i >= 512) {
        shipx = (1 - SHEIGHT)<<8 | 255;
        i = 1 - SHEIGHT;
    }
    else if (i <= -SHEIGHT) {
        shipx = 511<<8;
        i = 511;
    }
    if (j >= 342) {
        shipy = (1 - SHEIGHT)<<8 | 255;
        j = 1 - SHEIGHT;
    }
    else if (j <= -SHEIGHT) {
        shipx = 341<<8;
        j = 341;
    }
    intshipx = i;
    intshipy = j;
    /* check all corners of the ship to see if it ran
       into something */
    if (~check_dot(check1x[rot_pos]+i, check1x[rot_posy]+j,
        FALSE))
        if (hit(check1x[rot_pos]+i, check1x[rot_posy]+j,
            FALSE))
            dead = TRUE;
    if (~check_dot(check2x[rot_pos]+i, check2x[rot_posy]+j,
        FALSE))
        if (hit(check2x[rot_pos]+i, check2x[rot_posy]+j,
            FALSE))
            dead = TRUE;
    if (~check_dot(check3x[rot_pos]+i, check3x[rot_posy]+j,
        FALSE))
        if (hit(check3x[rot_pos]+i, check3x[rot_posy]+j,
            FALSE))
            dead = TRUE;
    if (dead)
        /* note that dead can also be set by check_dot */
        hyper_count = DEAD_TIME;
    safe = TRUE;
    hx = CENTERX;
    hy = CENETRY;
    rot_pos = 0;
    start_explosion(i + SCENTER, j + (SCENTER - 7));
    start_explosion(i + SCENTER+6, j + (SCENTER + 4));
    start_explosion(i + SCENTER-6, j + (SCENTER + 4));

    /* subtract 1 from num_ships (one byte used for
       each digit) */
    if (num_ships & 0xff)
        num_ships--;
    else
        num_ships += 9 - 256;
    if (a_count)
        a_count = ALIEN_TIME;
    }
    draw_fig(i, j, ship_fig, SHEIGHT);
    key = *((long *) 378);
    if (key & 0x10000) {     /* fire button (shift key) */
        if (key_down) {
            /* only good if key goes from up to down */
            sptr = shot;
            for (i = 0; sptr->life_count && i < NUMSHOTS;
                i++, sptr++)
                /* if not all shots are out already */
                if (i < NUMSHOTS) {
                    setasound(SHOT_SOUND);
                    sptr->addx = shotaddx[rot_pos] +
                        (shipxv>>8);
                    sptr->addy = shotaddx[rot_posy] +
                        (shipyv>>8);
                    sptr->x = (shotaddx[rot_pos]<<1) +
                        intshipx + SCENTER;
                    sptr->y = (shotaddx[rot_posy]<<1) + j +
                        SCENTER;
                    sptr->life_count = SHOT_LIFE;
                }
        }
        key_down = FALSE
    }
    else key_down = TRUE;
    if (key & 0x2000000) {
        /* if spacebar down then hyperspace */
        hx = ((unsigned) random()) % (512-32);
        hy = ((unsigned) random()) % (342-32);
        hyper_count = HYPER_TIME;
        safe = FALSE;
    }
}

/* Return the angle (0-16) where x,y lies in respect to 0,0.
   This routine is used by the small alien ship to aim at player. */
int shot_angle(x, y)
int x, y;
{
    int angle;
    int absx, absy;

    absx = x > 0 ? x : -x;
    absy = y > 0 ? y : -y;

    if (absy > absx<<2)
        angle = 0;
    else if (absy >= absx<<1)
        angle = 1;
    else if (absx > absy<<2)
        angle = 4;
    else if (absx >= absy<<1)
        angle = 3;
    else
        angle = 2;

    if (x > 0) {
        if (y > 0)
            return 8 - angle;
        else
            return angle;
    } else {
        if (y > 0)
            return 8 + angle;
        else
            return (16 - angle) & 15;
    }
}

/* draw the large alien ship */
draw_aship()
{
    register struct shotrec *sptr;
    int rand;
    static long *afig_def = alien;
    static move_count;
    static ashipyv;

    setbsound(BSAUCER_SOUND);

    oldashipx = ashipx;
    oldashipy = ashipy;

    rand = random() & 3;

    /* change vertical direction every 32 dots */
    if (!(ashipx & 31)) {
        if (ashipyv) {
            if (rand & 1)
                ashipyv = 0;
        } else {
            if (rand == 0)
                ashipyv = 1;
            else if (rand == 1)
                ashipyv = -1;
        }
    }

    if (ashipx < 64 || ashipx > (512-64))
        ashipyv = 0;

    ashipy += ashipyv;
    ashipx += ashipxv;

    if (ashipy <= -ASHEIGHT)
        ashipy = 341;
    else if (ashipy >= 342)
        ashipy = 1 - ASHEIGHT;

    if (aship_dead || ashipx >= 512 || ashipx <= -32) {
        a_count = ALIEN_TIME;
    } else if (aship_dead) {
        start_explosion(ashipx + (ASWIDTH/2),
                        ashipy + (ASHEIGHT/2));
    }

    draw_fig(ashipx, ashipy, afig_def, ASHEIGHT);

    sptr = &shot[NUMSHOTS];

    if (!sptr->life_count) {
        setasound(SHOT_SOUND);
        rand = random() & 15;
        sptr->addx = shotaddx[rand];
        sptr->addy = shotaddx[(rand - 4) & 15];
        sptr->x = (sptr->addx<<1) + ashipx + (ASHEIGHT/2);
        sptr->y = (sptr->addy<<1) + ashipy + (ASHEIGHT/2);
        sptr->life_count = SHOT_LIFE;
    }

    move_count++;

    if (move_count & 1) {
        if (shipxv == 1) {
        }
    }

    afig_def += ASHEIGHT;

    if (afig_def == alien + (ASHEIGHT*3))
        afig_def -= ASHEIGHT*3;
}

/* Little alien ship */
draw_little_ship()
{
    register struct shotrec *sptr;
    int rand;
    static long *afig_def = small_alien;
    static move_count;
    static ashipyv;

    setbsound(LSAUCER_SOUND);

    oldashipx = ashipx;
    oldashipy = ashipy;

    rand = random() & 3;

    if (!(ashipx & 31)) {
        if (ashipyv) {
            if (rand & 1)
                ashipyv = 0;
        } else {
            if (rand == 0)
                ashipyv = 1;
            else if (rand == 1)
                ashipyv = -1;
        }
    }

    if (ashipx < 64 || ashipx > (512-64))
        ashipyv = 0;

    ashipy += ashipyv;
    ashipx += ashipxv;

    if (ashipy <= -LASHEIGHT)
        ashipy = 341;
    else if (ashipy >= 342)
        ashipy = 1 - LASHEIGHT;

    if (aship_dead || ashipx >= 512 || ashipx <= -32) {
        a_count = ALIEN_TIME;
    } else if (aship_dead) {
        start_explosion(ashipx + (LASWIDTH/2),
                        ashipy + (LASHEIGHT/2));
    }

    draw_fig(ashipx, ashipy, afig_def, LASHEIGHT);

    sptr = &shot[NUMSHOTS];

    if (!sptr->life_count) {
        setasound(SHOT_SOUND);
        rand = shot_angle(intshipx - ashipx,
                          intshipy - ashipy);
        sptr->addx = shotaddx[rand];
        sptr->addy = shotaddx[(rand - 4) & 15];
        sptr->x = (sptr->addx<<1) + ashipx + (LASHEIGHT/2);
        sptr->y = (sptr->addy<<1) + ashipy + (LASHEIGHT/2);
        sptr->life_count = SHOT_LIFE;
    }

    move_count++;

    if (move_count & 1) {
        if (shipxv == 1) {
        }
    }

    afig_def += LASHEIGHT;

    if (afig_def == small_alien + (LASHEIGHT*3))
        afig_def -= LASHEIGHT*3;
}

/* Sound handling */
setasound(sound)
int sound;
{
    if (!running || sound >= wsound) {
        wsound = sound;
        startsound = TRUE;
    }
}

setbsound(sound)
int sound;
{
    if (!running || sound > wsound) {
        wsound = sound;
        startsound = TRUE;
    }
}

/* draw score and ships */
draw_score()
{
    register int *digptr;

    digptr = &score[SCORE_DIGITS];

    asm {
Loop:
        move.l back_screen(A4), A0
        adda #4*64, A0
        move #SCORE_DIGITS-1, D1
        addq #1, A0
        move -(digptr), D0
        lea digits(A4), A1
        adda D0, A1
        asl #3, D0
        adda D0, A1
        jsr drawd
        dbf D1, Loop
    }
}

/* add to score */
add_to_score(val, pos)
int val, pos;
{
    int save;

    save = score[4];
    score[pos] += val;

    while (score[pos] >= 10) {
        score[pos] -= 10;
        if (pos < SCORE_DIGITS-1)
            score[++pos]++;
    }

    if (save != score[4]) {
        num_ships++;
        setasound(NEWSHIP_SOUND);
        if ((num_ships & 0xff) > 9)
            num_ships += 256 - 10;
    }
}

/* initialize game structures */
initgamestuff()
{
    expand_smalldef(small_meteor, small_mdefs, SMALLHEIGHT, 0);
    expand_smalldef(small_shadowmask,
        &small_mdefs[SMALLHEIGHT*16], SMALLHEIGHT, 0);

    expand_def(medium_meteor, medium_mdefs, MEDHEIGHT, 0);
    expand_def(medium_shadowmask,
        &medium_mdefs[MEDHEIGHT*24], MEDHEIGHT, 0);

    expand_bigdef(big_meteor, big_mdefs, BIGHEIGHT, 0);
    expand_bigdef(big_shadowmask,
        &big_mdefs[BIGHEIGHT*32], BIGHEIGHT, 0);

    expand_ships();
}

/* MAIN GAME LOOP */
game()
{
    int i;
    long key;
    int k;
    int bump_count;
    static which_bump;
    int big[100];
    EventRecord the_event;

    HideCursor();

    front_screen = (char *)SCREEN1;
    back_screen  = (char *)SCREEN2;

    *chrscrn |= 64;
    primary_screen = 0;

    first = NULL;
    freeptr = NULL;

    for (i = 0; i < N; i++) {
        meteor[i].next = freeptr;
        freeptr = &meteor[i];
    }

    for (i = 0; i < SCORE_DIGITS; i++)
        score[i] = 0;

    for (i = 0; i < NUMSHOTS+1; i++)
        shot[i].life_count = 0;

    shipx = CENTERX<<8;
    shipy = CENTERY<<8;

    intshipx = CENTERX;
    intshipy = CENTERY;

    oldshipx = oldshipy = 0;

    shipxv = shipyv = 0;

    dead = FALSE;

    ashipx = ashipy = 0;

    open_sound();
    clear_screen();

    hyper_count = 0;
    aship_counter = 0;
    k = 0;

    num_ships = START_SHIPS;
    done_count = DONE_TIME;
    start_count = START_TIME;
    a_count = ALIEN_TIME;

    /* loop continues... */
}

/* erase figure */
erase_fig(x, y, height)
register int x, y;
{
    int count;

    if (y >= 342 || y <= -height || x >= 512 || x <= -32)
        return;

    count = (342 - 1) - y;
    if (count >= height)
        count = height - 1;

    if (y < 0) {
        count += y;
        y = 0;
    }
}

/* smaller erase */
smallerase_fig(x, y)
register int x, y;
{
    int count;

    count = 342 - y - 1;
    if (count > SMALLHEIGHT - 1)
        count = SMALLHEIGHT - 1;

    if (y < 0) {
        count += y;
        y = 0;
    }

    if (x >= 512 - 32)
        x = 512 - 32;
    else if (x < 0)
        x = 0;
}

/* big erase */
bigerase_fig(x, y)
register int x, y;
{
    int count;

    count = 342 - y - 1;
    if (count > BIGHEIGHT - 1)
        count = BIGHEIGHT - 1;

    if (y < 0) {
        count += y;
        y = 0;
    }

    if (x >= 512 - 64)
        x = 512 - 64;
    else if (x < 0)
        x = 0;
}

/* draw medium asteroid */
draw_fast(x, y, def)
register int x, y;
register char *def;
{
    int count;

    count = 342 - y - 1;
    if (count >= MEDHEIGHT)
        count = MEDHEIGHT - 1;

    if (y < 0) {
        def += (-y - y - y)<<1;
        count += y;
        y = 0;
    }
}

/* small asteroid */
smalldraw_fast(x, y, def)
register int x, y;
register char *def;
{
    int count;

    count = 342 - y - 1;
    if (count >= SMALLHEIGHT)
        count = SMALLHEIGHT - 1;

    if (y < 0) {
        def += -y << 2;
        count += y;
        y = 0;
    }
}

/* big asteroid */
bigdraw_fast(x, y, def)
register int x, y;
register char *def;
{
    int count;

    count = (342 - 1) - y;
    if (count >= BIGHEIGHT)
        count = BIGHEIGHT - 1;

    if (y < 0) {
        def -= y<<3;
        count += y;
        y = 0;
    }
}

/* general figure drawing */
draw_fig(x, y, def, height)
register int x, y;
register long *def;
int height;
{
    int count;

    count = 342 - y - 1;

    if (count >= height)
        count = height - 1;

    if (y < 0) {
        def += -y;
        count += y;
        y = 0;
    }
}

/* draw dot */
draw_dot(x, y)
register int x, y;
{
    if (x > 510 || x < 0 || y < 0 || y > 340)
        return;
}

/* erase dot */
erase_dot(x, y)
register int x, y;
{
    if (x > 510 || x < 0 || y < 0 || y > 340)
        return;
}

/* expand definition */
expand_def(orig, new, height, shiftin)
register char *orig, *new;
{
    int i, j;
    register long first;
    register int second;

    for (j = 0; j < height; j++) {
        for (i = 0; i < 16; i++) {
            new += height * 6;
        }
        new -= height*6*16 - 6;
    }
}

/* expand small */
expand_smalldef(orig, new, height, shiftin)
register char *orig, *new;
{
    int i, j;
    register long first;

    for (j = 0; j < height; j++) {
        for (i = 0; i < 16; i++) {
            new += height * 4;
        }
        new -= height*4*16 - 4;
    }
}

/* expand big */
expand_bigdef(orig, new, height, shiftin)
register char *orig, *new;
{
    int i, j;
    register long first;
    register int second;

    for (j = 0; j < height; j++) {
        for (i = 0; i < 16; i++) {
            new += height * 8;
        }
        new -= height*8*16 - 8;
    }
}

/*	This routine gets the value of a bit out of a list of long words. y tells
	which long word. x contains which bit. */

get_bit(x,y, matrix) char *matrix; {
    int val;
    matrix += ((y<<2) + (x>>3));
    val = *matrix & (128>>(x&7));
    return(val !=0);
}

/*  This routine sets a bit in an array of long words.
    y tells which long word and x tells which bit.  */

set_bit(x, y, val, matrix)char *matrix; {
    matrix += ((y<<2) + (x>>3));
    *matrix |= val << (7 - x&7);
}

/*	This routine makes 16 rotated postions out of 3 definitions of the player's ship.
	It does it one bit at a time. It takes about 3 seconds. */
	
expand_ships() {
    register int i, j;
    int k;
    for (j = 0; j < 3; j++)    /* invert ships */
        for (i = 0; i <16*4; i++) {
            ships[j][i] = ~ ships[j][i];
            f1ships[j][i] = ~ f1ships[j][i];
            f2ships[j][i] = ~ f2ships[j][i];
        }
    for (k = 0; k <= 1; k++) {
        for (i = 0; i < 29; i++)
            for (j = 0; j < 29; j++) {
                set_bit(i, j, get_bit(28-j, 28-i, ships[k]),
                    ships[4-k]);
                set_bit(i, j, get_bit(28-j, 28-i, f1ships[k]),
                    f1ships[4-k]);
                set_bit(i, j, get_bit(28-j, 28-i, f2ships[k]),
                    f2ships[4-k]);
            }
    }
    for (k = 0; k <= 3; k++) {
        for (i = 0; i < 29; i++)
            for (j = 0; j < 29; j++) {
                set_bit(i, j, get_bit(i, 28-j, ships[k]),
                    ships[8-k]);
                set_bit(i, j, get_bit(i, 28-j, f1ships[k]),
                    f1ships[8-k]);
                set_bit(i, j, get_bit(i, 28-j, f2ships[k]),
                    f2ships[8-k]);
            }
    }
    for (k = 1; k <= 7; k++) {
        for (i = 0; i < 29; i++)
            for (j = 0; j < 29; j++) {
                set_bit(i, j, get_bit(28-i, j, ships[k]),
                    ships[16-k]);
                set_bit(i, j, get_bit(28-i, j, f1ships[k]),
                    f1ships[16-k]);
                set_bit(i, j, get_bit(28-i, j, f2ships[k]),
                    f2ships[16-k]);
            }
    }
}

/* Sound routines for Megaroids by Mitch Bunnell */

overlay "game"

#define VBase       (char *)0xefe1fe
#define SoundLow    0x7fd00
#define SndBufWLen  0x0172

extern long tickcount();

long old_tick;
int wsound;    /* which sound is being played */

/* sound info for explosion sound */
char pamp1[] = {
    20,128, 20,112, 20,96, 20,80, 20,64,
    20,48, 30,32, 30,24, 30,16, 30,12, 30,8,
    10,0, 0,0
};

char pl1[] = {
    36,36,36,36,36,36,36,36,36,36,36,36,36,
    36,36,36,36,36,36,36,36,36,36,36,36,
    36,36,36,36,36,36,36,36,36,36,36,36,36
};

char sound1_List[420];

/* fire sound */
char pamp2[] = {
    85,64, 70,128, 58,64, 54,32, 48,32, 43,16,
    39,8, 36,4, 30,2, 30,0, 0,0
};

char pl2[] = {
    8,9,10,11,12,13,14,15,16,17,18,19,20,21,
    22,23,24,25,26,27,28,29,30
};

char sound2_List[495];

/* big saucer sound */
char pl3[] = {
    35,34,33,32,31,30,31,32,33,34,35
};

char pamp3[] = {
    125,200, 0,0
};

char sound3_List[125];

/* little saucer sound */
char pl4[] = {
    15,14,13,12,11,10,11,12,13,14,15
};

char pamp4[] = {
    250,200, 70,200, 0,0
};

char sound4_List[320];

/* new ship sound */
char pl5[] = {
    10,10,10,10,10,10,10,10,10,10,
    148,148,148,148,148,148,148,148,148,148,
    10,10,10,10,10,10,10,10,10,10,
    148,148,148,148,148,148,148,148,148,148,
    10,10,10,10,10,10,10,10,10,10
};

char pamp5[] = {
    170,255, 190,255, 35,0,
    170,255, 190,255, 35,0,
    170,255, 200,255, 0,0
};

char sound5_List[1160];

/* low bump sound */
char pamp6[] = {
    6,128, 6,120, 6,112, 6,104, 6,96, 6,88,
    6,80, 6,72, 6,64, 6,56, 6,48, 6,40, 6,32,
    6,24, 6,16, 6,8, 0,0
};

char pl6[] = {
    62,62,62,62,62,62,62,62,62,62,62,62,62,62,
    62,62
};

char sound6_List[230];

/* high bump sound */
char pamp7[] = {
    6,128, 6,120, 6,112, 6,104, 6,96, 6,88,
    6,80, 6,72, 6,64, 6,56, 6,48, 6,40, 6,32,
    6,24, 6,16, 6,8, 0,0
};

char pl7[] = {
    60,60,60,60,60,60,60,60,60,60,60,60,60,60,
    60,60
};

char sound7_List[210];

/* sound list tables */
unsigned char *tblsound[] = {
    sound6_List, sound7_List,
    sound2_List, sound1_List,
    sound3_List, sound4_List,
    sound5_List
};

unsigned char *tblpl[] = {
    pl6, pl7, pl2, pl1, pl3, pl4, pl5
};

int tblsize[] = {
    sizeof(pl6), sizeof(pl7), sizeof(pl2),
    sizeof(pl1), sizeof(pl3), sizeof(pl4),
    sizeof(pl5)
};

unsigned char *tblpamp[] = {
    pamp6, pamp7, pamp2, pamp1,
    pamp3, pamp4, pamp5
};

unsigned tblpolyl[] = {
    1, 1, 8, 0x4000, 1, 1, 1
};

/* runtime sound state */
int period, pcount, oldv, running;
unsigned char *save_psound, *save_per;
unsigned randat;

/* initialize sound */
init_sound()
{
    int i;

    i = wsound; /* rotate through sounds */
    save_per = tblpl[i];
    period = *save_per;
    pcount = period;
    save_psound = tblsound[i] + 1;
    oldv = *tblsound[i];
    running = tblsize[i];
}

/* random number routine */
rand(pcl)
unsigned pcl;
{
    int t1, t2;

    if (pcl > 1) {
        t1 = randat;
        t2 = ((randat >>= 1) >> 1);

        if (!((t1 ^ t2) & 1))
            randat |= pcl;
        else
            randat &= -pcl;   /* SUSPECTED TRANSCRIPTION ERROR: likely ~pcl (bitwise NOT),
                                  not -pcl (two's-complement negation).  -pcl collapses randat
                                  to zero within ~13 iterations; ~pcl produces proper LFSR noise.
                                  Swift port uses ~pcl.  See SoundData.swift cRand(). */

        return (randat & 0xff);
    }
    else
        return (0xff);
}

/* open sound routine */
open_sound()
{
    int i, j, temp;
    unsigned char *pamp, *psound_list;

    wsound = 0;

    for (i = 0; i < sizeof(tblpamp)/4; i++) {
        pamp = tblpamp[i];
        psound_list = tblsound[i];

        randat = 87367;
        temp = 0;

        do {
            j = *pamp++;

            do {
                if (rand(tblpolyl[i]) & 1)
                    *psound_list++ =
                        (((temp = -temp) & 0xff) *
                         (int)*pamp) / 0x100;
                else
                    *psound_list++ = 0;

            } while (--j);

            pamp++;

        } while (*pamp);
    }

    running = 0;
    do_sound();

    /* clear sound list (because running is 0) */
    *VBase &= 0x7f;   /* turn sound on */
}

/* do the sound (call 1/60 sec) */
do_sound()
{
    if (running) {   /* fill the sound buffer */

        period = *save_per++;

        asm {
            MOVE.L  #SoundLow, A0      ; point to sound buffer
            MOVE    #SndBufWLen-1, D0  ; get buffer length
            MOVE.L  save_psound(A4), A1 ; pointer in sound list
            MOVE    period(A4), D1     ; period
            MOVE    pcount(A4), D2     ; period count
            MOVE    oldv(A4), D3       ; old volume

LOOP:
            MOVE.B  D3, (A0)           ; repeat old amplitude
            ADDQ    #2, A0             ; next byte
            SUBQ    #1, D2             ; decrement period count
            DBEQ    D0, LOOP           ; loop or end of period
            BNE     DONE               ; if not end of period

            MOVE    D1, D2             ; reset period count
            MOVE.B  (A1)+, D3          ; new amplitude
            DBF     D0, LOOP

DONE:
            MOVE.L  A1, save_psound(A4) ; save pointer
            MOVE    D2, pcount(A4)      ; save count
            MOVE    D3, oldv(A4)        ; save amplitude
        }

        --running;
    }
    else {
        asm {
            move.l  #SoundLow, A0
            move    #370-1, D0
lp:
            clr.b   (A0)
            addq    #2, A0
            dbf     D0, lp
        }
    }
}

/* close sound */
close_sound()
{
    *VBase |= ~0x7f;
}

/*	Definition of little ship figure that is beside the number of ships
	left digits (top left of screen) */
	
short small_ship[] = {
		0xF7, 0xF7, 0xE3, 0xEB, 0xC9, 0xC9,
        0x88, 0x88, 0x88, 0xC9};

/*	Definition of the first three rotated positions of
	the player's ship with no flame. */

int ships[16][16*4] = {
	{	0xFFFF, 0xFFFF, 0xFFFD, 0xFFFF, 0xFFFD, 0xFFFF,
		0xFFF8, 0xFFFF, 0xFFF8, 0xFFFF, 0xFFF2, 0x7FFF,
		0xFFF2, 0x7FFF, 0xFFF2, 0x7FFF, 0xFFE2, 0x3FFF,
		0xFFE2, 0x3FFF, 0xFFC2, 0x1FFF, 0xFFC2, 0x1FFF,
		0xFFC2, 0x1FFF, 0xFF82, 0x0FFF, 0xFF82, 0x0FFF,
		0xFF02, 0x07FF, 0xFF02, 0x07FF, 0xFF02, 0x07FF,
		0xFE02, 0x03FF, 0xFE02, 0x03FF, 0xFF02, 0x07FF,
		0xFFC2, 0x1FFF, 0xFFF2, 0x7FFF, 0xFFFF, 0xFFFF,
		0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF,
		0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF,
		0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF},
	{	0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF, 0xEFFF,
		0xFFFF, 0xCFFF, 0xFFFF, 0x8FFF, 0xFFFF, 0x2FFF,
		0xFFFE, 0x2FFF, 0xFFFC, 0x4FFF, 0xFFF8, 0x4FFF,
		0xFFF0, 0x8FFF, 0xFFE0, 0x8FFF, 0xFFC1, 0x0FFF,
		0xFF81, 0x0FFF, 0xFF01, 0x0FFF, 0xFE02, 0x0FFF,
		0xFC02, 0x0FFF, 0xFC04, 0x0FFF, 0xFC04, 0x0FFF,
		0xFE04, 0x0FFF, 0xFF08, 0x0FFF, 0xFF88, 0x0FFF,
		0xFFD0, 0x0FFF, 0xFFF0, 0x1FFF, 0xFFFF, 0xFFFF,
		0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF,
		0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF,
		0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF},
	/* BAD VALUES THAT MATCH ORIGINAL PDF
	{	0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF,
		0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF,
		0xFFFF, 0xF9FF, 0xFFFF, 0xE1FF, 0xFFFF, 0x0BFF,
		0xFFFC, 0x13FF, 0xFFE0, 0x27FF, 0xFF80, 0x47FF,
		0xFC00, 0x87FF, 0xF801, 0x0FFF, 0xF802, 0x0FFF,
		0xFC04, 0x1FFF, 0xFC08, 0x1FFF, 0xFC10, 0x1FFF,
		0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF, 0xFE20, 0x3FFF,
		0xFE40, 0x3FFF, 0xFF80, 0x7FFF, 0xFF80, 0x7FFF,
		0xFFE0, 0x7FFF, 0xFFFC, 0xFFFF, 0xFFFF, 0xFFFF,
		0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF,
		0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF}, */
	/* CORRECTED DATA BLOCK */
	{	0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF,
		0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF,
		0xFFFF, 0xF9FF, 0xFFFF, 0xE1FF, 0xFFFF, 0x0BFF,
		0xFFFC, 0x13FF, 0xFFE0, 0x27FF, 0xFF80, 0x47FF,
		0xFC00, 0x87FF, 0xF801, 0x0FFF, 0xF802, 0x0FFF,
		0xFC04, 0x1FFF, 0xFC08, 0x1FFF, 0xFC10, 0x1FFF,
		0xFE20, 0x3FFF, 0xFE40, 0x3FFF, 0xFF80, 0x7FFF,
		0xFF80, 0x7FFF, 0xFFE0, 0x7FFF, 0xFFFC, 0xFFFF,
		0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF,
		0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF,
		0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF},
	};
	
/*	First three rotated positions of the ship with a small flame */

int f1ships[16][16*4] = {
	{	0xFFFF, 0xFFFF, 0xFFFD, 0xFFFF, 0xFFFD, 0xFFFF,
		0xFFF8, 0xFFFF, 0xFFF8, 0xFFFF, 0xFFF2, 0x7FFF,
		0xFFF2, 0x7FFF, 0xFFF2, 0x7FFF, 0xFFE2, 0x3FFF,
		0xFFE2, 0x3FFF, 0xFFC2, 0x1FFF, 0xFFC2, 0x1FFF,
		0xFFC2, 0x1FFF, 0xFF82, 0x0FFF, 0xFF82, 0x0FFF,
		0xFF02, 0x07FF, 0xFF02, 0x07FF, 0xFF02, 0x07FF,
		0xFE02, 0x03FF, 0xFE02, 0x03FF, 0xFF02, 0x07FF,
		0xFFC2, 0x1FFF, 0xFFF2, 0x7FFF, 0xFFFF, 0xFFFF,
		0xFFEF, 0xBFFF, 0xFFF2, 0x7FFF, 0xFFF8, 0xFFFF,
		0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF,
		0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF},
	{	0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF, 0xEFFF,
		0xFFFF, 0xCFFF, 0xFFFF, 0x8FFF, 0xFFFF, 0x2FFF,
		0xFFFE, 0x2FFF, 0xFFFC, 0x4FFF, 0xFFF8, 0x4FFF,
		0xFFF0, 0x8FFF, 0xFFE0, 0x8FFF, 0xFFC1, 0x0FFF,
		0xFF81, 0x0FFF, 0xFF01, 0x0FFF, 0xFE02, 0x0FFF,
		0xFC02, 0x0FFF, 0xFC04, 0x0FFF, 0xFC04, 0x0FFF,
		0xFE04, 0x0FFF, 0xFF08, 0x0FFF, 0xFF88, 0x0FFF,
		0xFED0, 0x0FFF, 0xFF70, 0x1FFF, 0xFF3F, 0xFFFF,
		0xFF81, 0xFFFF, 0xFF9F, 0xFFFF, 0xFFBF, 0xFFFF,
		0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF,
		0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF},
	/* BAD VALUES THAT MATCH ORIGINAL PDF
	{	0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF,
		0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF,
		0xFFFF, 0xF9FF, 0xFFFF, 0xE1FF, 0xFFFF, 0x0BFF,
		0xFFFC, 0x13FF, 0xFFE0, 0x27FF, 0xFF80, 0x47FF,
		0xFC00, 0x87FF, 0xF801, 0x0FFF, 0xF802, 0x0FFF,
		0xFC04, 0x1FFF, 0xFC08, 0x1FFF, 0xFC10, 0x1FFF,
		0xFE20, 0x3FFF, 0xFFFF, 0xFFFF, 0xFE20, 0x3FFF,
		0xFA40, 0x3FFF, 0xFB80, 0x7FFF, 0xFB80, 0x7FFF,
		0xF9E0, 0x7FFF, 0xF83C, 0xFFFF, 0xFFFF, 0xFFFF,
		0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF,
		0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF},*/
	/* CORRECTED DATA BLOCK */
	{	0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF,
		0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF,
		0xFFFF, 0xF9FF, 0xFFFF, 0xE1FF, 0xFFFF, 0x0BFF,
		0xFFFC, 0x13FF, 0xFFE0, 0x27FF, 0xFF80, 0x47FF,
		0xFC00, 0x87FF, 0xF801, 0x0FFF, 0xF802, 0x0FFF,
		0xFC04, 0x1FFF, 0xFC08, 0x1FFF, 0xFC10, 0x1FFF,
		0xFE20, 0x3FFF, 0xFE20, 0x3FFF, 0xFA40, 0x3FFF,
		0xFB80, 0x7FFF, 0xFB80, 0x7FFF, 0xF9E0, 0x7FFF,
		0xF83C, 0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF,
		0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF,
		0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF},
	};

/*	First three rotated positions of the ship with a large flame */

int f2ships[16][16*4] = {
	{	0xFFFF, 0xFFFF, 0xFFFD, 0xFFFF, 0xFFFD, 0xFFFF,
		0xFFF8, 0xFFFF, 0xFFF8, 0xFFFF, 0xFFF2, 0x7FFF,
		0xFFF2, 0x7FFF, 0xFFF2, 0x7FFF, 0xFFE2, 0x3FFF,
		0xFFE2, 0x3FFF, 0xFFC2, 0x1FFF, 0xFFC2, 0x1FFF,
		0xFFC2, 0x1FFF, 0xFF82, 0x0FFF, 0xFF82, 0x0FFF,
		0xFF02, 0x07FF, 0xFF02, 0x07FF, 0xFF02, 0x07FF,
		0xFE02, 0x03FF, 0xFE02, 0x03FF, 0xFF02, 0x07FF,
		0xFFC2, 0x1FFF, 0xFFF2, 0x7FFF, 0xFFBF, 0xEFFF,
		0xFF9F, 0xCFFF, 0xFFCF, 0x9FFF, 0xFFC2, 0x1FFF,
		0xFFE0, 0x3FFF, 0xFFF0, 0x7FFF, 0xFFF8, 0xFFFF,
		0xFFFD, 0xFFFF, 0xFFFF, 0xFFFF},
	{	0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF, 0xEFFF,
		0xFFFF, 0xCFFF, 0xFFFF, 0x8FFF, 0xFFFF, 0x2FFF,
		0xFFFE, 0x2FFF, 0xFFFC, 0x4FFF, 0xFFF8, 0x4FFF,
		0xFFF0, 0x8FFF, 0xFFE0, 0x8FFF, 0xFFC1, 0x0FFF,
		0xFF81, 0x0FFF, 0xFF01, 0x0FFF, 0xFE02, 0x0FFF,
		0xFC02, 0x0FFF, 0xFC04, 0x0FFF, 0xFC04, 0x0FFF,
		0xFE04, 0x0FFF, 0xFF08, 0x0FFF, 0xFD88, 0x0FFF,
		0xFCD0, 0x0FFF, 0xFCF0, 0x1FFF, 0xFCFF, 0xFFFF,
		0xFC7E, 0x7FFF, 0xFC60, 0xFFFF, 0xFE07, 0xFFFF,
		0xFE0F, 0xFFFF, 0xFE3F, 0xFFFF, 0xFEFF, 0xFFFF,
		0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF},
	{	0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF,
		0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF,
		0xFFFF, 0xF9FF, 0xFFFF, 0xE1FF, 0xFFFF, 0x0BFF,
		0xFFFC, 0x13FF, 0xFFE0, 0x27FF, 0xFF80, 0x47FF,
		0xFC00, 0x87FF, 0xF801, 0x0FFF, 0xF802, 0x0FFF,
		0xFC04, 0x1FFF, 0xFC08, 0x1FFF, 0xF410, 0x1FFF,
		0xF620, 0x3FFF, 0xE640, 0x3FFF, 0xE780, 0x7FFF,
		0xE780, 0x7FFF, 0xE7E0, 0x7FFF, 0xC3FC, 0xFFFF,
		0xC00F, 0xFFFF, 0xC03F, 0xFFFF, 0xC3FF, 0xFFFF,
		0xBFFF, 0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF,
		0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF},
	};
	
int small_meteor[] = {
		0xF1FF, 0xFFFF, 0xE07F, 0xFFFF, 0xD03F, 0xFFFF,
		0xA01F, 0xFFFF, 0xF41F, 0xFFFF, 0xA81F, 0xFFFF,
		0xD01F, 0xFFFF, 0xAA3F, 0xFFFF, 0xDDBF, 0xFFFF,
		0xF57F, 0xFFFF, 0xFAFF, 0xFFFF
	};

/* PDF Version
int medium_meteor[] = {
		0xFC0F, 0xFFFF, 0xFA04, 0x1FFF, 0xF502, 0x0FFF,
		0xF404, 0x07FF, 0xFA00, 0x03FF, 0xD540, 0x03FF,
		0xBAA0, 0x03FF, 0xFE40, 0x03FF, 0xBE20, 0x27FF,
		0xDD00, 0x47FF, 0xFE80, 0x27FF, 0xF740, 0x47FF,
		0xFEA0, 0x87FF, 0xFD48, 0x07FF, 0xEFA8, 0x0FFF,
		0xDD50, 0x1FFF, 0xEFA8, 0x3FFF, 0xFFF5, 0x7FFF,
		0xFAEA, 0xFFFF, 0xFF5F, 0xFFFF, 0xFFFF, 0xFFFF,
		0xFFFF, 0xFFFF
	};
vs Original Game Dump */

int medium_meteor[] = {
		0xFC0F, 0xFFFF, 0xFA04, 0x1FFF, 0xF502, 0x0FFF,
		0xF404, 0x07FF, 0xFA00, 0x03FF, 0xD540, 0x03FF,
		0xBAA0, 0x03FF, 0xFE40, 0x03FF, 0xBE20, 0x27FF,
		0xDD00, 0x4FFF, 0xFE80, 0x27FF, 0xF740, 0x47FF,
		0xFEA0, 0x87FF, 0xFD48, 0x07FF, 0xEFA8, 0x0FFF,
		0xDD50, 0x1FFF, 0xEFA8, 0x3FFF, 0xFFF5, 0x7FFF,
		0xFAEA, 0xFFFF, 0xFF5F, 0xFFFF, 0xFFFF, 0xFFFF,
		0xFFFF, 0xFFFF
	};

/* PDF Version
int big_meteor[] = {
		0xFFFF, 0x83FF, 0xFFFF, 0xFFFF, 0x003F, 0xFFFF,
		0xFFFC, 0x000F, 0xFFFF, 0xFFF0, 0x0003, 0xFFFF,
		0xFFC0, 0x0001, 0xFFFF, 0xFF00, 0x0000, 0x0FFF,
		0xFE80, 0x0000, 0x03FF, 0xFD40, 0x0000, 0x01FF,
		0xFA80, 0x0000, 0x00FF, 0xFD00, 0x0005, 0x00FF,
		0xFA80, 0x0008, 0x007F, 0xF404, 0x0014, 0x007F,
		0xEA04, 0x0008, 0x007F, 0xD508, 0x0010, 0x007F,
		0xBAA0, 0x0000, 0x007F, 0x5540, 0x0000, 0x013F,
		0xE880, 0x0000, 0x021F, 0x7440, 0x0000, 0x051F,
		0xBA80, 0xA000, 0x029F, 0x7741, 0x0000, 0x055F,
		0xAFAA, 0x0000, 0x00BF, 0x7544, 0x0010, 0x005F,
		0xEEAA, 0x08A8, 0x009F, 0x7575, 0x5140, 0x011F,
		0xEEFA, 0x0A0A, 0x0A3F, 0x7D54, 0x5500, 0x147F,
		0xEAEA, 0x2A80, 0x2A7F, 0x7D54, 0x0540, 0x1DFF,
		0xFAEA, 0x00A0, 0x3B7F, 0xFBDA, 0x0055, 0x7F7F,
		0xFFB5, 0x680A, 0xAAFF, 0xFFDA, 0xB415, 0x75FF,
		0xFFAD, 0x6AAA, 0xABFF, 0xF7D7, 0xD5D5, 0x57FF,
		0xFAEE, 0xAAB7, 0xAFFF, 0xFDDD, 0x5E57, 0x7FFF,
		0xFEFE, 0xAEBB, 0xFFFF, 0xFFFF, 0xD7FF, 0xFFFF,
		0xFFAB, 0xEEEB, 0xFFFF, 0xFFD7, 0x7F57, 0xFFFF,
		0xFFFE, 0xFEFF, 0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF,
		0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF,
		0xFFFF, 0xFFFF, 0xFFFF
	};
vs Original Game Dump */

int big_meteor[] = {
		0xFFFF, 0x83FF, 0xFFFF, 0xFFFF, 0x003F, 0xFFFF,
		0xFFFC, 0x000F, 0xFFFF, 0xFFF0, 0x0003, 0xFFFF,
		0xFFC0, 0x0001, 0xFFFF, 0xFF00, 0x0000, 0x0FFF,
		0xFE80, 0x0000, 0x03FF, 0xFD40, 0x0000, 0x01FF,
		0xFA80, 0x0000, 0x00FF, 0xFD00, 0x0005, 0x00FF,
		0xFA80, 0x0008, 0x007F, 0xF404, 0x0014, 0x007F,
		0xEA04, 0x0008, 0x007F, 0xD508, 0x0010, 0x007F,
		0xBAA0, 0x0000, 0x007F, 0x5540, 0x0000, 0x013F,
		0xE880, 0x0000, 0x021F, 0x7440, 0x0000, 0x051F,
		0xBA80, 0xA000, 0x029F, 0x7741, 0x0000, 0x055F,
		0xAFAA, 0x0000, 0x00BF, 0x7544, 0x0010, 0x005F,
		0xEEAA, 0x08A8, 0x009F, 0x7575, 0x5140, 0x011F,
		0xEAFA, 0xA0A0, 0x0A3F, 0x7D54, 0x5500, 0x147F,
		0xEAEA, 0x2A80, 0x2A7F, 0x7D54, 0x0540, 0x1DFF,
		0xFAEA, 0x00A0, 0x3B7F, 0xFBDA, 0x0055, 0x7F7F,
		0xFFB5, 0x680A, 0xAAFF, 0xFFDA, 0xB415, 0x75FF,
		0xFFAD, 0x6AAA, 0xABFF, 0xF7D7, 0xD5D5, 0x57FF,
		0xFAEE, 0xAAB7, 0xAFFF, 0xFDDD, 0x5E57, 0x7FFF,
		0xFEFE, 0xAEBB, 0xFFFF, 0xFFFF, 0xD7FF, 0xFFFF,
		0xFFAB, 0xEEEB, 0xFFFF, 0xFFD7, 0x7F57, 0xFFFF,
		0xFFFE, 0xFEFF, 0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF,
		0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF,
		0xFFFF, 0xFFFF, 0xFFFF
	};

	
/*	Small asteroid shadow mask */

int small_shadowmask[] = {
		0x0E00, 0, 0x1F80, 0, 0x3FC0, 0, 0x7FE0, 0,
		0xFFE0, 0, 0xFFE0, 0, 0xFFE0, 0, 0xFFC0, 0,
		0xFFC0, 0, 0x7F80, 0, 0x3F00, 0
	};
	
int medium_shadowmask[] = {
		0x03F0, 0x0000, 0x07FF, 0xE000, 0x0FFF, 0xF000,
		0x0FFF, 0xF800, 0x1FFF, 0xFC00, 0x3FFF, 0xFC00,
		0x7FFF, 0xFC00, 0xFFFF, 0xFC00, 0xFFFF, 0xF800,
		0xFFFF, 0xF000, 0xFFFF, 0xFC00, 0xFFFF, 0xFC00,
		0x7FFF, 0xFC00, 0x7FFF, 0xFC00, 0x7FFF, 0xF800,
		0x3FFF, 0xF000, 0x3FFF, 0xE000, 0x3FFF, 0xC000,
		0x3FFF, 0x8000, 0x1FFF, 0x0000, 0x03E0, 0x0000,
		0x0000, 0x0000
	};

int big_shadowmask[] = {
		0x0000, 0x7C00, 0x0000, 0x0000, 0xFFC0, 0x0000,
		0x0003, 0xFFF0, 0x0000, 0x000F, 0xFFFC, 0x0000,
		0x003F, 0xFFFE, 0x0000, 0x00FF, 0xFFFF, 0xF000,
		0x01FF, 0xFFFF, 0xFC00, 0x03FF, 0xFFFF, 0xFE00,
		0x07FF, 0xFFFF, 0xFF00, 0x07FF, 0xFFFF, 0xFF00,
		0x0FFF, 0xFFFF, 0xFF80, 0x0FFF, 0xFFFF, 0xFF80,
		0x1FFF, 0xFFFF, 0xFF80, 0x3FFF, 0xFFFF, 0xFF80,
		0x7FFF, 0xFFFF, 0xFF80, 0xFFFF, 0xFFFF, 0xFFC0,
		0xFFFF, 0xFFFF, 0xFFE0, 0xFFFF, 0xFFFF, 0xFFE0,
		0xFFFF, 0xFFFF, 0xFFE0, 0xFFFF, 0xFFFF, 0xFFE0,
		0xFFFF, 0xFFFF, 0xFFE0, 0xFFFF, 0xFFFF, 0xFFE0,
		0xFFFF, 0xFFFF, 0xFFC0, 0xFFFF, 0xFFFF, 0xFF80,
		0xFFFF, 0xFFFF, 0xFF80, 0xFFFF, 0xFFFF, 0xFF80,
		0x7FFF, 0xFFFF, 0xFF80, 0x7FFF, 0xFFFF, 0xFF80,
		0x7FFF, 0xFFFF, 0xFF00, 0x3FFF, 0xFFFF, 0xFE00,
		0x1FFF, 0xFFFF, 0xFC00, 0x0FFF, 0xFFFF, 0xF800,
		0x07FF, 0xFFFF, 0xF000, 0x03FF, 0xFFFF, 0xE000,
		0x01FF, 0xFFFF, 0x8000, 0x00FF, 0xFFFF, 0x0000,
		0x007F, 0xFFFF, 0x0000, 0x003F, 0xFFFE, 0x0000,
		0x000F, 0xFFF8, 0x0000
	};
	
short digits[] = {
		0xE7, 0xDB, 0xBD, 0xBD, 0xBD, 0xBD, 0xBD, 0xDB, 0xE7,
		0xEF, 0xCF, 0xEF, 0xEF, 0xEF, 0xEF, 0xEF, 0xEF, 0xEF,
		0xE3, 0xDD, 0xBD, 0xFD, 0xFB, 0xF7, 0xEF, 0xDF, 0x81,
		0x81, 0xFB, 0xF7, 0xE7, 0xFB, 0xFD, 0xFD, 0xBB, 0xC7,
		0xFD, 0xF9, 0xF5, 0xED, 0xDD, 0xBD, 0x80, 0xFD, 0xFD,
		0x81, 0xBF, 0xBF, 0x83, 0xFD, 0xFD, 0xFD, 0xBD, 0xC3,
		0xE3, 0xDF, 0xBF, 0x83, 0xBD, 0xBD, 0xBD, 0xBD, 0xC3,
		0x81, 0xFD, 0xFB, 0xFB, 0xF7, 0xF7, 0xEF, 0xEF, 0xEF,
		0xC3, 0xBD, 0xBD, 0xC3, 0xBD, 0xBD, 0xBD, 0xBD, 0xC3,
		0xC3, 0xBD, 0xBD, 0xBD, 0xBD, 0xC1, 0xFD, 0xFB, 0xC7
	};
	
long alien[] = {
		0x00078000, 0x001FE000, 0x002FF000, 0x005FF800,
		0x002FF800, 0x0057F800, 0x00000000, 0x02D7FF00,
		0x05ABFF80, 0x0AD7FEC0, 0x15EFFF60, 0x2BD7FFB0,
		0x55EFFF98, 0xABD7FFFC, 0x00000000,
		0xCF3CF3CC, 0xCF3CF3CC, 0x4F3CF3C8,

		0x00078000, 0x001FE000, 0x002FF000, 0x005FF800,
		0x002FF800, 0x0057F800, 0x00000000, 0x02D7FF00,
		0x05ABFF80, 0x0AD7FEC0, 0x15EFFF60, 0x2BD7FFB0,
		0x55EFFF98, 0xABD7FFFC, 0x00000000,

		0xF3CF3CF0, 0xF3CF3CF0, 0x73CF3CF0,
		0x00078000, 0x001FE000, 0x002FF000, 0x005FF800,
		0x002FF800, 0x0057F800, 0x00000000, 0x02D7FF00,
		0x05ABFF80, 0x0AD7FEC0, 0x15EFFF60, 0x2BD7FFB0,
		0x55EFFF98, 0xABD7FFFC, 0x00000000,
		0x3CF3CF3C, 0x3CF3CF3C, 0x3CF3CF38
	};

long small_alien[] = {
		0x07800000, 0x0FC00000, 0x0FC00000, 0x00000000,
		0x3FF00000, 0x5B680000,
		0xFFFC0000, 0x00000000, 0x7FF80000, 0x1FE00000,
		0x07800000, 0x0FC00000, 0x0FC00000, 0x00000000,
		0x3FF00000, 0x6DB00000,
		0xFFFC0000, 0x00000000, 0x7FF80000, 0x1FE00000,
		0x07800000, 0x0FC00000, 0x0FC00000, 0x00000000,
		0x3FF00000, 0x36D80000,
		0xFFFC0000, 0x00000000, 0x7FF80000, 0x1FE00000
	};
	