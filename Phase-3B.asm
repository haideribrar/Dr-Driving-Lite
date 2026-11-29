[org 0x0100]
jmp start

; Every rectangle in the lists below is written as:
; x, y, width, height, colour
; and every list ends with 0xFFFF so the loop knows where to stop.

; Sky on top and grass at the bottom
backgroundRects:
dw 0, 0, 320, 87, 11
dw 0, 87, 320, 113, 2
dw 0xFFFF

; Dashes of the two lane lines. Each entry is: first row, number of rows
; (the dashes are bigger near the bottom because they are closer to us)
; (only used by drawlanedashes, which is not used)
dashRows:
dw 93, 8
dw 109, 9
dw 131, 10
dw 0xFFFF

; Element 4: two cars drawn as boxes, each one sits in its own lane
; (not used, the cars are drawn live by drawlivecars)
carRects:
dw 118, 108, 22, 12, 9 ; blue car body (left lane)
dw 121, 109, 16, 4, 0 ; blue car window
dw 119, 115, 4, 3, 12 ; blue car left light
dw 135, 115, 4, 3, 12 ; blue car right light
dw 171, 94, 11, 8, 3 ; teal car body (right lane, far away so smaller)
dw 173, 95, 7, 2, 0 ; teal car window
dw 171, 99, 2, 2, 12 ; teal car left light
dw 179, 99, 2, 2, 12 ; teal car right light
dw 0xFFFF

; Dashboard, time bar, speed box, fuel bar and the wheel spokes
dashboardRects:
dw 0, 167, 320, 33, 8 ; dashboard (dark gray strip)

; Element 1: time bar
dw 10, 20, 3, 1, 0 ; rounded top of the bar
dw 9, 21, 5, 119, 0 ; black bar
dw 10, 140, 3, 1, 0 ; rounded bottom of the bar
dw 9, 75, 5, 65, 12 ; red part, this is the time left
dw 10, 140, 3, 1, 12 ; red rounded bottom

; Element 6: speed box
dw 98, 172, 58, 25, 0 ; black box
dw 97, 173, 60, 23, 0 ; black box a bit wider so corners look round
dw 98, 172, 58, 1, 7 ; gray border: top
dw 98, 196, 58, 1, 7 ; gray border: bottom
dw 97, 173, 1, 23, 7 ; gray border: left
dw 156, 173, 1, 23, 7 ; gray border: right

; Element 7: fuel bar
dw 176, 179, 60, 10, 7 ; gray border
dw 177, 180, 58, 8, 0 ; black inside
dw 177, 180, 29, 8, 10 ; green part (half full)

; Element 8: the two spokes of the steering wheel
dw 265, 177, 36, 6, 0 ; left spoke
dw 300, 177, 20, 6, 0 ; right spoke
dw 0xFFFF

; Element 2 and the small labels. Every text entry is written as:
; row, column, colour, length, then the characters
; (row and column are on the 40 x 25 text grid, not pixels)
; The table ends when the row is 0xFF.
textTable:
db 0, 4, 15, 17
db 'DIST 420 / 1000 m'
db 1, 4, 14, 10
db 'SCORE 4793'
db 1, 0, 15, 4
db 'Time'
db 22, 14, 14, 3
db '078'
db 23, 14, 7, 4
db 'km/h'
db 21, 22, 7, 4
db 'FUEL'
db 24, 22, 7, 1
db 'E'
db 24, 29, 7, 1
db 'F'
db 0xFF

; ----------------------------------------------------------
; putpixel
; Draws one single pixel directly in video memory.
; Parameters (in registers):
; CX = x position
; DX = y position
; AL = colour
; Called from: drawsteeringwheel (for every pixel of the ring and hub)
; All registers are saved and restored.
; ----------------------------------------------------------
putpixel:
push ax
push bx
push dx
push di
push es
mov bl, al ; keep the colour safe because mul will destroy AX
mov ax, 320
mul dx ; AX = y * 320 (this also changes DX)
add ax, cx ; AX = y * 320 + x
mov di, ax
mov ax, 0xA000 ; segment of video memory
mov es, ax
mov [es:di], bl ; write the colour of the pixel
pop es
pop di
pop dx
pop bx
pop ax
ret

; ----------------------------------------------------------
; fillrect
; Fills a rectangle with one colour, one row at a time.
; Parameters (passed on the stack, push them in this order):
; push x
; push y
; push width (must not be 0)
; push height (must not be 0)
; push colour
; Stack positions inside the routine after "mov bp, sp":
; [bp+12] = x, [bp+10] = y, [bp+8] = width,
; [bp+6] = height, [bp+4] = colour
; The routine removes its 5 parameters itself (ret 10).
; Called from: drawrectlist, drawbonnet (also drawroad and drawlanedashes,
; but those two are not used)
; All registers are saved and restored.
; ----------------------------------------------------------
fillrect:
push bp
mov bp, sp
push ax
push cx
push dx
push di
push es
mov ax, 0xA000 ; segment of video memory
mov es, ax
mov ax, 320
mul word [bp+10] ; AX = y * 320
add ax, [bp+12] ; AX = y * 320 + x
mov di, ax ; DI = first pixel of the rectangle
mov al, [bp+4] ; colour
mov dx, [bp+6] ; DX = rows left to draw
cld
fillRowLoop:
mov cx, [bp+8] ; CX = pixels in one row
push di
rep stosb ; fill one row with the colour
pop di
add di, 320 ; go to the next row
dec dx
jnz fillRowLoop
pop es
pop di
pop dx
pop cx
pop ax
pop bp
ret 10

; ----------------------------------------------------------
; drawrectlist
; Draws every rectangle of a list by calling fillrect for each.
; Parameters (in register):
; SI = address of the list (list must end with 0xFFFF)
; Note: SI is changed, it points to the end of the list afterwards.
; Called from: runhighway and runparking (for the background and
; the dashboard lists)
; ----------------------------------------------------------
drawrectlist:
push ax
nextRect:
mov ax, [si]
cmp ax, 0xFFFF ; end of the list?
je listDone
push word [si] ; x
push word [si+2] ; y
push word [si+4] ; width
push word [si+6] ; height
push word [si+8] ; colour
call fillrect
add si, 10 ; each rectangle takes 5 words = 10 bytes
jmp nextRect
listDone:
pop ax
ret

; ----------------------------------------------------------
; drawroad (element 3)
; Draws the gray road with a white edge on both sides.
; The road starts at the horizon (row 87) with a half width of 11
; pixels and becomes 1.5 pixels wider on every row going down,
; so it looks like it is going far away. It stops at row 167
; where the bonnet starts.
; Parameters: none
; Called from: nobody, drawliveroad is used instead because the road
; has to move with the car. It is only here because phase 1 is part
; of this file.
; All registers are saved and restored.
; ----------------------------------------------------------
drawroad:
push ax
push bx
push cx
push dx
push si
mov dx, 87 ; DX = current row, start at the horizon
roadRowLoop:
mov ax, dx
sub ax, 87 ; AX = rows below the horizon
mov bx, ax
shr bx, 1
add ax, bx ; AX = 1.5 * rows
add ax, 11 ; AX = half width of the road on this row
mov cx, 160
sub cx, ax ; CX = left edge of the road
shl ax, 1 ; AX = full width of the road
mov bx, cx ; BX = left edge
mov si, ax ; SI = width

; gray part of the road (one row high)
push bx
push dx
push si
mov ax, 1
push ax
mov ax, 8
push ax
call fillrect

; white edge on the left side (3 pixels wide)
push bx
push dx
mov ax, 3
push ax
mov ax, 1
push ax
mov ax, 15
push ax
call fillrect

; white edge on the right side (3 pixels wide)
mov ax, bx
add ax, si
sub ax, 3
push ax
push dx
mov ax, 3
push ax
mov ax, 1
push ax
mov ax, 15
push ax
call fillrect

inc dx ; next row
cmp dx, 167 ; the bonnet starts here
jb roadRowLoop
pop si
pop dx
pop cx
pop bx
pop ax
ret

; ----------------------------------------------------------
; drawlanedashes (element 3)
; Draws the white dashes of the two lane lines. The lane lines
; are at 160 - (4 + rows/2) and 160 + (4 + rows/2) where rows is
; the number of rows below the horizon. The dashes get wider
; when they are closer to the player.
; Parameters: none (it reads the table dashRows)
; Called from: nobody, drawlivedashes is used instead because the
; dashes have to move. It is only here because phase 1 is part of this file.
; All registers are saved and restored.
; ----------------------------------------------------------
drawlanedashes:
push ax
push bx
push cx
push dx
push si
push di
mov si, dashRows
nextDash:
mov dx, [si] ; DX = first row of this dash
cmp dx, 0xFFFF ; end of the table?
je dashesDone
mov di, [si+2] ; DI = number of rows in this dash
dashRowLoop:
mov ax, dx
sub ax, 87 ; AX = rows below the horizon
mov bx, ax
shr bx, 1
add bx, 4 ; BX = distance of the lane line from the centre
mov cl, 4
shr ax, cl
inc ax ; AX = half width of the dash
mov cx, ax ; CX = half width of the dash

; dash on the left lane line
mov ax, 160
sub ax, bx
sub ax, cx
push ax
push dx
mov ax, cx
add ax, ax
push ax
mov ax, 1
push ax
mov ax, 15
push ax
call fillrect

; dash on the right lane line
mov ax, 160
add ax, bx
sub ax, cx
push ax
push dx
mov ax, cx
add ax, ax
push ax
mov ax, 1
push ax
mov ax, 15
push ax
call fillrect

inc dx ; next row of this dash
dec di
jnz dashRowLoop
add si, 4 ; next entry of the table
jmp nextDash
dashesDone:
pop di
pop si
pop dx
pop cx
pop bx
pop ax
ret

; ----------------------------------------------------------
; drawbonnet (element 5)
; Draws the orange (brown) bonnet of the car, column by column.
; The top of a column is 143 + d*d/1067 where d is how far the
; column is from the centre (x = 160), so the bonnet is curved.
; The bottom of every column is row 166.
; Parameters: none
; Called from: runhighway and runparking
; All registers are saved and restored.
; ----------------------------------------------------------
drawbonnet:
push ax
push bx
push cx
push dx
xor cx, cx ; CX = x, start from the left side
bonnetColumnLoop:
mov ax, cx
sub ax, 160
jge bonnetAbsDone
neg ax ; AX = distance from the centre (always positive)
bonnetAbsDone:
mul ax ; DX:AX = d * d
xor dx, dx
mov bx, 1067
div bx ; AX = d * d / 1067
add ax, 143 ; AX = top row of this column
mov bx, 167
sub bx, ax ; BX = height of this column
push cx ; x
push ax ; y
mov ax, 1
push ax ; width
push bx ; height
mov ax, 6
push ax ; colour brown (orange)
call fillrect
inc cx
cmp cx, 320
jb bonnetColumnLoop
pop dx
pop cx
pop bx
pop ax
ret

; ----------------------------------------------------------
; drawsteeringwheel (element 8)
; Draws the steering wheel with its centre at (300, 180).
; Every pixel in the area is checked using its squared distance
; from the centre:
; between 36*36 and 43*43 -> black (the ring)
; less than 12*12 -> light gray (the hub)
; The two spokes are already drawn by dashboardRects.
; Parameters: none
; Called from: runhighway and runparking
; All registers are saved and restored.
; ----------------------------------------------------------
drawsteeringwheel:
push ax
push bx
push cx
push dx
push si
push di
mov si, 137 ; SI = y, start from the top of the wheel
wheelRowLoop:
mov di, 257 ; DI = x, start from the left of the wheel
wheelColumnLoop:
mov ax, di
sub ax, 300
jge wheelXAbsDone
neg ax
wheelXAbsDone:
mul ax ; AX = (x - 300) squared
mov bx, ax
mov ax, si
sub ax, 180
jge wheelYAbsDone
neg ax
wheelYAbsDone:
mul ax ; AX = (y - 180) squared
add bx, ax ; BX = squared distance from the centre
cmp bx, 1849 ; 43 * 43, outside the ring?
ja wheelNextColumn
cmp bx, 1296 ; 36 * 36, inside the ring?
jb checkHub
mov al, 0 ; ring is black
jmp wheelDrawPixel
checkHub:
cmp bx, 144 ; 12 * 12, between the ring and the hub?
ja wheelNextColumn
mov al, 7 ; hub is light gray
wheelDrawPixel:
mov cx, di
mov dx, si
call putpixel
wheelNextColumn:
inc di
cmp di, 320
jb wheelColumnLoop
inc si
cmp si, 200
jb wheelRowLoop
pop di
pop si
pop dx
pop cx
pop bx
pop ax
ret

; ----------------------------------------------------------
; printalltext (element 2 and all the labels)
; Prints every text of textTable using BIOS INT 10h, service 13h.
; For every text the registers are set like this:
; DH = row, DL = column, BL = colour, CX = length,
; ES:BP = address of the characters, BH = page 0
; Parameters: none (ES must already be equal to CS, this is done
; in the main program, because the texts are inside our program)
; Called from: runhighway and runparking
; All registers are saved and restored.
; ----------------------------------------------------------
printalltext:
push ax
push bx
push cx
push dx
push si
push bp
mov si, textTable
nextText:
mov dh, [si] ; DH = row
cmp dh, 0xFF ; end of the table?
je textDone
mov dl, [si+1] ; DL = column
mov bl, [si+2] ; BL = colour
mov cl, [si+3] ; CL = length of the text
mov ch, 0
mov bp, si
add bp, 4 ; ES:BP = the characters of the text
mov ax, 0x1300 ; service 13h, print string
mov bh, 0 ; page 0
push si
push cx
int 0x10
pop cx
pop si
add si, 4 ; skip row, column, colour and length
add si, cx ; skip the characters, now at the next text
jmp nextText
textDone:
pop bp
pop si
pop dx
pop cx
pop bx
pop ax
ret

; ----------------------------------------------------------
; drawgamescreen
; Draws the complete Phase 1 screen. The order matters because
; things drawn later are on top of things drawn earlier
; (back to front).
; Parameters: none
; Called from: nobody, runhighway draws the same pieces one by one (it
; skips the road and the cars because they are drawn live).
; It is only here because phase 1 is part of this file.
; ----------------------------------------------------------
drawgamescreen:
mov si, backgroundRects ; sky and grass
call drawrectlist
call drawroad ; road and white edges
call drawlanedashes ; lane lines
mov si, carRects ; traffic
call drawrectlist
call drawbonnet ; bonnet
mov si, dashboardRects ; dashboard, bars, speed box
call drawrectlist
call drawsteeringwheel ; steering wheel
call printalltext ; all the text
ret


; Everything above this line is the code of phase 1. Its routines draw the
; static part of the screen once and that picture is saved in a background
; buffer. Every frame the background is copied into a back buffer, the
; moving things are drawn on it and the back buffer is copied to the screen.
bgseg:
dw 0 ; segment of the background buffer (the saved static picture)
backseg:
dw 0 ; segment of the back buffer (the frame that is being drawn)
oldkb:
dd 0 ; old keyboard routine (offset and segment)
oldtimer:
dd 0 ; old timer routine (offset and segment)

tickflag:
db 0 ; timerisr sets it to 1 for every frame
anykey:
db 0 ; set to 1 when any key is pressed
kup:
db 0 ; key flags (kup, kdown, kspace, kleft, kright, kesc): 1 while the key is held down
kdown:
db 0
kspace:
db 0
kleft:
db 0
kright:
db 0
kesc:
db 0
pendleft:
db 0 ; lane change requests, taken by updategame
pendright:
db 0
revflag:
db 0 ; 1 while the car is reversing
state:
db 0 ; 0 playing, 1 level complete, 2 time is up, 3 out of fuel

speed:
dw 0 ; km/h, 0 to 120
dist:
dw 0 ; metres covered, 0 to 1000
distacc:
dw 0 ; left over distance, in 1/64 metre
score:
dw 0
timeleft:
dw 2023 ; frames left (119 * 17)
fuel:
dw 3480 ; fuel units (58 * 60)
fuelacc:
dw 0 ; speed is added here, every 34 uses one unit of fuel
lanepos:
dw 16 ; camera position: lane 0, 1, 2 = 0, 16, 32 (starts in the middle)
lanetarget:
dw 16 ; the lane the camera is moving to
dashoff:
dw 0 ; how far the lane dashes moved (1/64 metre)
framecnt:
dw 0 ; frames played
crashtimer:
dw 0 ; frames left to show the crash text
numend:
dw 0 ; x where the last number drawn ended

; The 6 traffic cars: distance ahead (1/64 metre), lane and colour.
; The cars come in 3 patterns, 40 metres apart. A pattern has two cars, the
; second one 3 metres behind the first, and it blocks two lanes. Only one
; lane is free: lane 0 in the first pattern, lane 1 in the second and lane 2
; in the third. The patterns repeat.
carz:
dw 2560, 2752, 5120, 5312, 7680, 7872
carzinit:
dw 2560, 2752, 5120, 5312, 7680, 7872 ; start distances, copied to carz by initgame
carlane:
db 1, 2, 0, 2, 0, 1 ; lane of each car
carcol:
db 9, 3, 14, 13, 15, 10 ; colour of each car

; temporary values used by drawlivecars for the car that is being drawn
; (the parking routines drawparkedcar, drawcone and drawletterp use them too)
carRows:
dw 0 ; rows below the horizon
laneWidth:
dw 0 ; width of a lane on that row
carCenter:
dw 0 ; x of the centre of the car
carWidth:
dw 0 ; width of the car (3/4 of a lane)
carHeight:
dw 0 ; height of the car
carLeft:
dw 0 ; left edge of the car
carTop:
dw 0 ; top edge of the car
lightWidth:
dw 0 ; width of a tail light
lightHeight:
dw 0 ; height of a tail light
lightY:
dw 0 ; y of the tail lights

; texts of the hud and the end screen, every text ends with 0
textDist:
db 'DIST ', 0
textOf:
db ' / 1000 m', 0
textScore:
db 'SCORE ', 0
textCrash:
db 'CRASH! -50', 0
textRev:
db 'R', 0
textKey:
db 'PRESS ANY KEY', 0
msgComplete:
db 'LEVEL COMPLETE!', 0
msgTimeUp:
db 'TIME IS UP!', 0
msgNoFuel:
db 'OUT OF FUEL!', 0
endMsgTable:
dw 0, msgComplete, msgTimeUp, msgNoFuel ; message of each state
endXTable:
dw 0, 100, 116, 112 ; x position of the message
endColorTable:
db 0, 10, 12, 12 ; colour of the message

font:
times 128*8 db 0 ; 8x8 font copied from the BIOS ROM, 128 characters * 8 bytes

; rows 143 to 166 of the bonnet: first x, number of pixels
bonnetSpans:
dw 128, 65
dw 114, 93
dw 104, 113
dw 95, 131
dw 87, 147
dw 80, 161
dw 74, 173
dw 68, 185
dw 63, 195
dw 57, 207
dw 52, 217
dw 47, 227
dw 43, 235
dw 38, 245
dw 34, 253
dw 30, 261
dw 26, 269
dw 22, 277
dw 18, 285
dw 14, 293
dw 11, 299
dw 7, 307
dw 4, 313
dw 0, 320

; rows 137 to 166 of the steering wheel ring: x1, count1, x2, count2
; (a count of 0 means there is no such part on that row)
wheelRingSpans:
dw 300, 1, 0, 0
dw 291, 19, 0, 0
dw 288, 25, 0, 0
dw 285, 31, 0, 0
dw 282, 37, 0, 0
dw 280, 40, 0, 0
dw 279, 41, 0, 0
dw 277, 43, 0, 0
dw 276, 16, 309, 11
dw 274, 15, 312, 8
dw 273, 13, 315, 5
dw 272, 12, 317, 3
dw 271, 11, 319, 1
dw 270, 11, 0, 0
dw 269, 10, 0, 0
dw 268, 10, 0, 0
dw 267, 10, 0, 0
dw 266, 10, 0, 0
dw 266, 9, 0, 0
dw 265, 9, 0, 0
dw 264, 9, 0, 0
dw 264, 8, 0, 0
dw 263, 8, 0, 0
dw 262, 9, 0, 0
dw 262, 8, 0, 0
dw 261, 8, 0, 0
dw 261, 8, 0, 0
dw 261, 7, 0, 0
dw 260, 8, 0, 0
dw 260, 7, 0, 0

; ----------------------------------------------------------
; kbisr
; Our own keyboard interrupt routine, it replaces INT 9 while the game
; runs (see hookinterrupts).
; For every key we use it keeps a flag: 1 while the key is held down and
; 0 after it is released. The release code of a key is its press code + 0x80.
; For left and right it also sets a "pending" request when the key goes
; down, so holding the key down changes only one lane.
; We write to memory with the cs: prefix because DS can be anything when
; an interrupt happens.
; Parameters: none (the CPU calls it when a key is pressed or released)
; Called from: hardware interrupt 9
; All registers are saved and restored.
; ----------------------------------------------------------
kbisr:
push ax
in al, 0x60 ; read the scan code from the keyboard
cmp al, 0x80 ; release codes are 0x80 or more
jae keyUp ; a release does not count as "any key"
mov byte [cs:anykey], 1
; up arrow: 0x48 pressed, 0xC8 released
keyUp:
cmp al, 0x48
jne keyUpReleased
mov byte [cs:kup], 1
jmp isrEnd
keyUpReleased:
cmp al, 0xC8
jne keyDown
mov byte [cs:kup], 0
jmp isrEnd
; down arrow: 0x50 pressed, 0xD0 released
keyDown:
cmp al, 0x50
jne keyDownReleased
mov byte [cs:kdown], 1
jmp isrEnd
keyDownReleased:
cmp al, 0xD0
jne keySpace
mov byte [cs:kdown], 0
jmp isrEnd
; space: 0x39 pressed, 0xB9 released
keySpace:
cmp al, 0x39
jne keySpaceReleased
mov byte [cs:kspace], 1
jmp isrEnd
keySpaceReleased:
cmp al, 0xB9
jne keyLeft
mov byte [cs:kspace], 0
jmp isrEnd
; left arrow: 0x4B pressed, 0xCB released
keyLeft:
cmp al, 0x4B
jne keyLeftReleased
cmp byte [cs:kleft], 0 ; already held down?
jne isrEnd
mov byte [cs:kleft], 1
mov byte [cs:pendleft], 1
jmp isrEnd
keyLeftReleased:
cmp al, 0xCB
jne keyRight
mov byte [cs:kleft], 0
jmp isrEnd
; right arrow: 0x4D pressed, 0xCD released
keyRight:
cmp al, 0x4D
jne keyRightReleased
cmp byte [cs:kright], 0
jne isrEnd
mov byte [cs:kright], 1
mov byte [cs:pendright], 1
jmp isrEnd
keyRightReleased:
cmp al, 0xCD
jne keyEsc
mov byte [cs:kright], 0
jmp isrEnd
; Esc key: 0x01
keyEsc:
cmp al, 0x01
jne isrEnd
mov byte [cs:kesc], 1
; tell the interrupt controller that we are done (EOI)
isrEnd:
mov al, 0x20
out 0x20, al
pop ax
iret

; ----------------------------------------------------------
; timerisr
; Our own timer interrupt routine, it replaces INT 8 while the game runs.
; It only sets tickflag to 1. waitframe waits for that flag, so every
; timer tick is one frame of the game (about 24 frames per second).
; Parameters: none
; Called from: hardware interrupt 8
; All registers are saved and restored.
; ----------------------------------------------------------
timerisr:
push ax
mov byte [cs:tickflag], 1 ; a new frame can start
mov al, 0x20
out 0x20, al ; EOI to the interrupt controller
pop ax
iret

; ----------------------------------------------------------
; hookinterrupts
; Saves the old INT 8 and INT 9 addresses, puts timerisr and kbisr in
; their place and makes the timer chip tick about 24 times a second
; (divisor 49152, because 1193182 / 49152 is about 24).
; Parameters: none
; Called from: runhighway and runparking, once before the game loop
; All registers are saved and restored.
; ----------------------------------------------------------
hookinterrupts:
push ax
push es
xor ax, ax
mov es, ax ; ES = 0, the interrupt table starts at 0000:0000
mov ax, [es:9*4] ; every vector takes 4 bytes: number * 4
mov [oldkb], ax
mov ax, [es:9*4+2]
mov [oldkb+2], ax
mov ax, [es:8*4]
mov [oldtimer], ax
mov ax, [es:8*4+2]
mov [oldtimer+2], ax
; no interrupts while we change the table
cli
mov word [es:9*4], kbisr
mov [es:9*4+2], cs
mov word [es:8*4], timerisr
mov [es:8*4+2], cs
mov al, 0x36 ; timer 0, mode 3, 16 bit divisor
out 0x43, al
mov ax, 49152 ; divisor: about 24 ticks per second
out 0x40, al ; low byte of the divisor
mov al, ah
out 0x40, al ; high byte of the divisor
sti
pop es
pop ax
ret

; ----------------------------------------------------------
; restoreinterrupts
; Opposite of hookinterrupts: puts the old keyboard and timer routines back
; and sets the timer to its normal speed (18.2 ticks per second).
; Parameters: none
; Called from: runhighway and runparking, when the level ends
; All registers are saved and restored.
; ----------------------------------------------------------
restoreinterrupts:
push ax
push es
xor ax, ax ; divisor 0 means 65536
mov es, ax
cli
mov ax, [oldkb]
mov [es:9*4], ax
mov ax, [oldkb+2]
mov [es:9*4+2], ax
mov ax, [oldtimer]
mov [es:8*4], ax
mov ax, [oldtimer+2]
mov [es:8*4+2], ax
mov al, 0x36
out 0x43, al
xor ax, ax
out 0x40, al
out 0x40, al
sti
pop es
pop ax
ret

; ----------------------------------------------------------
; waitframe
; Waits until timerisr has set tickflag, then clears the flag again.
; Parameters: none
; Called from: runhighway and runparking (once per frame) and showendscreen
; ----------------------------------------------------------
waitframe:
cmp byte [tickflag], 0 ; did the timer set the flag?
je waitframe
mov byte [tickflag], 0 ; clear it for the next frame
ret

; ----------------------------------------------------------
; loadfont
; Copies the 8x8 shapes of characters 0 to 127 from the BIOS ROM into
; our font table, so drawchar can draw letters and digits in the back buffer.
; Uses INT 10h, AX = 1130h, BH = 3 (ROM 8x8 font), the answer is in ES:BP.
; Parameters: none
; Called from: start, once
; All registers are saved and restored.
; ----------------------------------------------------------
loadfont:
push ax
push bx
push cx
push si
push di
push bp
push ds
push es
; ask the BIOS where the ROM font is, the answer comes in ES:BP
mov ax, 0x1130
mov bx, 0x0300
int 0x10
; copy 128 characters * 8 bytes from the ROM to our font table
mov si, bp
mov di, font
mov cx, 128*8
push ds
push es
pop ds ; DS:SI = ROM font
pop es ; ES:DI = our font table
cld
rep movsb
pop es
pop ds
pop bp
pop di
pop si
pop cx
pop bx
pop ax
ret

; ----------------------------------------------------------
; savebackground
; Copies the whole screen (64000 bytes) from video memory into the
; background buffer. It is called once, after the static picture is drawn.
; Parameters: none (needs bgseg to be set)
; Called from: runhighway and runparking
; All registers are saved and restored.
; ----------------------------------------------------------
savebackground:
push ax
push cx
push si
push di
push ds
push es
mov ax, [bgseg]
mov es, ax
mov ax, 0xA000
mov ds, ax
xor si, si
xor di, di
mov cx, 32000 ; 32000 words = 64000 bytes
cld
rep movsw
pop es
pop ds
pop di
pop si
pop cx
pop ax
ret

; ----------------------------------------------------------
; flipscreen
; Copies the back buffer to the screen. It first waits for the vertical
; retrace (port 0x3DA, bit 3) so the picture does not tear.
; Parameters: none (needs backseg to be set)
; Called from: renderframe, renderparking, drawmenu and showendscreen
; All registers are saved and restored.
; ----------------------------------------------------------
flipscreen:
push ax
push cx
push dx
push si
push di
push ds
push es
mov dx, 0x3DA ; VGA status port
waitRetraceEnd:
in al, dx
test al, 8
jnz waitRetraceEnd ; wait until the retrace that may be running is over
waitRetraceStart:
in al, dx
test al, 8
jz waitRetraceStart ; wait for the next retrace to start
; copy the back buffer (DS:SI) to video memory (ES:DI)
mov ax, [backseg]
mov ds, ax
mov ax, 0xA000
mov es, ax
xor si, si
xor di, di
mov cx, 32000
cld
rep movsw
pop es
pop ds
pop di
pop si
pop dx
pop cx
pop ax
ret

; ----------------------------------------------------------
; fillbackrect
; Same as fillrect but it draws into the back buffer, and the rectangle is
; cut at the edges of the screen, so x and y may be negative (signed) and
; the rectangle may be bigger than the screen.
; Parameters (on the stack, push them in this order):
; push x, push y, push width, push height, push colour
; Positions after "mov bp, sp": [bp+12] = x, [bp+10] = y, [bp+8] = width,
; [bp+6] = height, [bp+4] = colour
; The routine removes its 5 parameters itself (ret 10).
; Called from: backrect, drawliveroad, drawdashrows, drawlivecars,
; drawwheeltop, drawparkedcar, drawcone, drawletterp, drawbay and drawparkhud
; All registers are saved and restored.
; ----------------------------------------------------------
fillbackrect:
push bp
mov bp, sp
push ax
push bx
push cx
push dx
push si
push di
push es
; cut the left and right sides
mov ax, [bp+12]
mov bx, [bp+8]
cmp ax, 0
jge leftClipDone
add bx, ax
xor ax, ax
leftClipDone:
mov cx, 320 ; room to the right of x
sub cx, ax
jle backRectDone
cmp bx, cx
jle rightClipDone
mov bx, cx
rightClipDone:
cmp bx, 0
jle backRectDone
; cut the top and the bottom
mov dx, [bp+10]
mov si, [bp+6]
cmp dx, 0
jge topClipDone
add si, dx
xor dx, dx
topClipDone:
mov cx, 200
sub cx, dx
jle backRectDone
cmp si, cx
jle bottomClipDone
mov si, cx
bottomClipDone:
cmp si, 0
jle backRectDone
; now it is the same as fillrect, but in the back buffer
mov cx, ax
mov ax, 320
mul dx
add ax, cx
mov di, ax
mov ax, [cs:backseg]
mov es, ax
mov al, [bp+4]
cld
backRowLoop:
mov cx, bx
push di
rep stosb
pop di
add di, 320
dec si
jnz backRowLoop
backRectDone:
pop es
pop di
pop si
pop dx
pop cx
pop bx
pop ax
pop bp
ret 10

; ----------------------------------------------------------
; backrect
; Shorter way to call fillbackrect, the values come in registers.
; Parameters: AX = x, BX = y, CX = width, DX = height, SI = colour
; Called from: drawhud, drawparkhud, drawmenu and showendscreen
; All registers are saved and restored.
; ----------------------------------------------------------
backrect:
push ax
push bx
push cx
push dx
push si
call fillbackrect
ret

; ----------------------------------------------------------
; drawchar
; Draws one character of the 8x8 font in the back buffer. Only the bits
; that are 1 are drawn, so the background stays visible around the letter.
; Parameters (on the stack, push them in this order):
; push x, push y, push colour, push character code (0 to 127)
; Positions after "mov bp, sp": [bp+10] = x, [bp+8] = y, [bp+6] = colour,
; [bp+4] = character code
; The routine removes its 4 parameters itself (ret 8).
; Called from: drawstring and drawnumber
; All registers are saved and restored.
; ----------------------------------------------------------
drawchar:
push bp
mov bp, sp
push ax
push bx
push cx
push dx
push si
push di
push es
mov ax, [cs:backseg]
mov es, ax
mov ax, 320
mul word [bp+8]
add ax, [bp+10]
mov di, ax
mov ax, [bp+4]
mov cl, 3
shl ax, cl ; every character takes 8 bytes
mov si, font
add si, ax
mov dl, [bp+6]
mov bx, 8
charRowLoop:
mov al, [si] ; one row of the character, 8 bits
mov cx, 8
charPixelLoop:
shl al, 1 ; the leftmost bit goes into the carry flag
jnc charNextPixel ; bit is 0, leave this pixel
mov [es:di], dl
charNextPixel:
inc di
loop charPixelLoop
add di, 312 ; start of the next row (320 - 8)
inc si
dec bx
jnz charRowLoop
pop es
pop di
pop si
pop dx
pop cx
pop bx
pop ax
pop bp
ret 8

; ----------------------------------------------------------
; drawstring
; Draws a string that ends with 0 in the back buffer, 8 pixels per letter.
; Parameters: SI = address of the string
; and on the stack: push x, push y, push colour
; Positions after "mov bp, sp": [bp+8] = x, [bp+6] = y, [bp+4] = colour
; The routine removes its 3 parameters itself (ret 6).
; Called from: printstring
; All registers are saved and restored.
; ----------------------------------------------------------
drawstring:
push bp
mov bp, sp
push ax
push bx
push si
mov bx, [bp+8]
stringLoop:
mov al, [si]
cmp al, 0 ; 0 is the end of the string
je stringDone
mov ah, 0
push bx
push word [bp+6]
push word [bp+4]
push ax
call drawchar
add bx, 8 ; next letter is 8 pixels to the right
inc si
jmp stringLoop
stringDone:
pop si
pop bx
pop ax
pop bp
ret 6

; ----------------------------------------------------------
; drawnumber
; Draws a number in the back buffer. The digits are found by dividing by
; 10 again and again. Zeros are added in front if the number has fewer
; digits than asked. The x position after the number is left in numend.
; Parameters: AX = the number
; and on the stack: push x, push y, push colour, push minimum digits
; Positions after "mov bp, sp": [bp+10] = x, [bp+8] = y, [bp+6] = colour,
; [bp+4] = minimum number of digits
; The routine removes its 4 parameters itself (ret 8).
; Called from: printnumber
; All registers are saved and restored.
; ----------------------------------------------------------
drawnumber:
push bp
mov bp, sp
push ax
push bx
push cx
push dx
push si
mov bx, 10
xor cx, cx
; take the digits apart, the last digit comes out first
digitLoop:
xor dx, dx
div bx
add dl, 0x30 ; digit to ascii
push dx
inc cx
cmp ax, 0
jnz digitLoop
; add zeros in front until there are enough digits
padZeros:
cmp cx, [bp+4]
jae printStart
mov dx, 0x30
push dx
inc cx
jmp padZeros
; the digits are popped in the right order and drawn one by one
printStart:
mov si, [bp+10]
printDigitLoop:
pop ax
push si
push word [bp+8]
push word [bp+6]
push ax
call drawchar
add si, 8
loop printDigitLoop
mov [numend], si ; remember where the number ended
pop si
pop dx
pop cx
pop bx
pop ax
pop bp
ret 8

; ----------------------------------------------------------
; printstring
; Shorter way to call drawstring, the values come in registers.
; Parameters: SI = string, AX = x, BX = y, DX = colour
; Called from: drawhud, drawparkhud, drawmenu and showendscreen
; All registers are saved and restored.
; ----------------------------------------------------------
printstring:
push ax
push bx
push dx
call drawstring
ret

; ----------------------------------------------------------
; printnumber
; Shorter way to call drawnumber, the values come in registers.
; Parameters: AX = number, BX = x, CX = y, DX = colour, SI = minimum digits
; Called from: drawhud, drawparkhud and showendscreen
; All registers are saved and restored.
; ----------------------------------------------------------
printnumber:
push bx
push cx
push dx
push si
call drawnumber
ret

; ----------------------------------------------------------
; lanetopixels
; Turns a position across the road into a distance in pixels from the
; centre of the screen. 16 units are one lane, so the answer is the
; position * lane width / 16. It works with negative positions too.
; Parameters: AX = signed position (1/16 of a lane), BX = width of a lane
; in pixels on the row that is being drawn
; Returns: AX = signed distance in pixels
; Called from: drawliveroad, drawdashrows, drawlivecars
; Only AX is changed.
; ----------------------------------------------------------
lanetopixels:
push cx
push dx
push si
xor si, si ; SI = 1 if the value is negative
cmp ax, 0
jge scaleValue
neg ax ; work with a positive value
mov si, 1
scaleValue:
mul bx
mov cl, 4
shr ax, cl ; divide by 16
cmp si, 0
je scaleDone
neg ax ; put the sign back
scaleDone:
pop si
pop dx
pop cx
ret

; ----------------------------------------------------------
; carcrash
; The player hit a car: the car stops, 50 points are taken off the score
; (never below 0), 200 units of fuel are lost (a bit more than 3 pixels of the fuel bar)
; and the crash text is shown for 18 frames.
; Parameters: none
; Called from: updategame and updateparking
; All registers are saved and restored.
; ----------------------------------------------------------
carcrash:
push ax
mov word [speed], 0
mov ax, [score]
cmp ax, 50 ; not below 0
jae scoreSubtract
xor ax, ax
jmp scoreSaved
scoreSubtract:
sub ax, 50
scoreSaved:
mov [score], ax
mov ax, [fuel]
cmp ax, 200 ; not below 0
jae fuelSubtract
xor ax, ax
jmp fuelSaved
fuelSubtract:
sub ax, 200
fuelSaved:
mov [fuel], ax
mov word [crashtimer], 18
pop ax
ret

; ----------------------------------------------------------
; initgame
; Puts every game value back to its start value and puts the 6 cars at
; their first places. It is called before a level begins.
; Parameters: none
; Called from: runhighway and runparking
; All registers are saved and restored.
; ----------------------------------------------------------
initgame:
push ax
push cx
push si
push di
push es
xor ax, ax
mov [speed], ax
mov [dist], ax
mov [distacc], ax
mov [score], ax
mov [fuelacc], ax
mov [dashoff], ax
mov [framecnt], ax
mov [crashtimer], ax
mov word [timeleft], 2023
mov word [fuel], 3480
mov word [lanepos], 16
mov word [lanetarget], 16
mov byte [state], 0
mov byte [revflag], 0
mov byte [pendleft], 0
mov byte [pendright], 0
mov byte [anykey], 0
push cs
pop es
; put the cars back at their start places
mov si, carzinit
mov di, carz
mov cx, 6
cld
rep movsw
pop es
pop di
pop si
pop cx
pop ax
ret

; ----------------------------------------------------------
; updategame
; One frame of game logic: lane changes, speed, reverse, traffic, lane
; dashes, distance, score, time, fuel and the check if the level is over.
; Distances are in 1/64 metre. At S km/h the car moves S * 3 / 4 units per
; frame (about S / 3.6 metres per second).
; Parameters: none (it works on the game variables and on the key flags)
; Called from: runhighway (game loop), once per frame
; All registers are saved and restored.
; ----------------------------------------------------------
updategame:
push ax
push bx
push cx
push dx
push si
push di
inc word [framecnt]

; lane change requests (set by kbisr)
cmp byte [pendleft], 0
je checkRightRequest
mov byte [pendleft], 0
cmp word [lanetarget], 0
je checkRightRequest
sub word [lanetarget], 16
checkRightRequest:
cmp byte [pendright], 0
je moveCamera
mov byte [pendright], 0
cmp word [lanetarget], 32
jae moveCamera
add word [lanetarget], 16
; slide the camera to the target lane, 4 units per frame
moveCamera:
mov ax, [lanepos]
cmp ax, [lanetarget]
je updateSpeed
jb cameraRight
sub ax, 4
jmp cameraSave
cameraRight:
add ax, 4
cameraSave:
mov [lanepos], ax

; speed: space brakes, up arrow accelerates, else the car slows down
updateSpeed:
mov ax, [speed]
cmp byte [kspace], 0
je checkAccelerate
cmp ax, 2
jae brakeStep
xor ax, ax
jmp speedSave
brakeStep:
sub ax, 2
jmp speedSave
checkAccelerate:
cmp byte [kup], 0
je checkCoast
cmp ax, 120 ; top speed is 120 km/h
jae speedSave
inc ax
jmp speedSave
checkCoast:
test word [framecnt], 3 ; slow down only on every 4th frame
jnz speedSave
cmp ax, 0
je speedSave
dec ax
speedSave:
mov [speed], ax

; reverse works only when the car is standing still
mov byte [revflag], 0
cmp ax, 0
jne checkReverse
cmp byte [kdown], 0
je checkReverse
cmp byte [kup], 0
jne checkReverse
mov byte [revflag], 1
; BX = how far the cars move in this frame
checkReverse:
cmp byte [revflag], 0
jne reverseMove
mov bx, ax
add bx, ax
add bx, ax
shr bx, 1
shr bx, 1 ; speed * 3 / 4
jmp moveReady
reverseMove:
mov bx, 6 ; moving backwards is slow
moveReady:
; traffic: DI = number of the car, SI = DI * 2 (carz holds words)
xor di, di
carLoop:
mov si, di
shl si, 1
mov ax, [carz+si]
cmp byte [revflag], 0
jne carAway
sub ax, bx
jmp checkCarClose
carAway:
add ax, bx
cmp ax, 20000
jle checkCarClose
mov ax, 20000
checkCarClose:
cmp ax, 320 ; closer than 5 metres?
jge carSave
push ax
mov al, [carlane+di]
mov ah, 0
mov cl, 4
shl ax, cl ; lane number * 16, the same units as lanetarget
cmp ax, [lanetarget] ; is the car in our lane?
pop ax
jne checkCarPassed
call carcrash ; yes, we crash
add ax, 7680 ; the car comes again from far away
jmp carSave
checkCarPassed:
cmp ax, 64 ; closer than 1 metre: the car has passed us
jge carSave
add ax, 7680
carSave:
mov [carz+si], ax
inc di
cmp di, 6
jb carLoop

; lane dashes move with the cars
mov ax, [dashoff]
cmp byte [revflag], 0
jne dashBackward
add ax, bx
cmp ax, 640
jb dashSave
sub ax, 640
jmp dashSave
dashBackward:
sub ax, bx
jae dashSave
add ax, 640
dashSave:
mov [dashoff], ax

; distance and score: 10 points for every metre (not when reversing)
cmp byte [revflag], 0
jne updateTime
mov ax, [distacc]
add ax, bx
distanceLoop:
cmp ax, 64 ; 64 units = 1 metre
jb distanceSave
sub ax, 64
inc word [dist]
add word [score], 10
jmp distanceLoop
distanceSave:
mov [distacc], ax

; time goes down, the crash text timer too
updateTime:
dec word [timeleft]
cmp word [crashtimer], 0
je updateFuel
dec word [crashtimer]

; fuel: a faster car burns more fuel
updateFuel:
mov ax, [speed]
cmp byte [revflag], 0
je fuelBurn
mov ax, 8
fuelBurn:
add [fuelacc], ax
fuelLoop:
cmp word [fuelacc], 34 ; a smaller number burns more fuel
jb checkEnd
sub word [fuelacc], 34
dec word [fuel]
jnz fuelLoop
; end of the level? 1 = complete, 2 = time is up, 3 = out of fuel
checkEnd:
cmp word [dist], 1000
jb checkTime
mov byte [state], 1
jmp updateDone
checkTime:
cmp word [timeleft], 0
jne checkFuel
mov byte [state], 2
jmp updateDone
checkFuel:
cmp word [fuel], 0
jne updateDone
mov byte [state], 3
updateDone:
pop di
pop si
pop dx
pop cx
pop bx
pop ax
ret

; ----------------------------------------------------------
; drawliveroad (element 3)
; The road of phase 1, but drawn in the back buffer and its centre moves
; sideways when the car changes lane. Half width is 11 + 1.5 * rows below
; the horizon, as in drawroad.
; Parameters: none (uses lanepos)
; Called from: renderframe
; All registers are saved and restored.
; ----------------------------------------------------------
drawliveroad:
push ax
push bx
push cx
push dx
push si
push di
xor si, si ; SI = rows below the horizon
liveRowLoop:
mov bx, si
add bx, 7 ; width of a lane on this row
mov ax, 16
sub ax, [lanepos] ; where the road centre is, compared to the car
call lanetopixels
add ax, 160 ; x of the centre of the road
mov cx, si
shr cx, 1
add cx, si
add cx, 11 ; half width of the road
mov di, ax
sub di, cx ; left edge of the road
mov dx, cx
add dx, dx ; full width
mov bx, si
add bx, 87 ; y of this row

; gray part of the road
push di
push bx
push dx
mov ax, 1
push ax
mov ax, 8
push ax
call fillbackrect

; white edge on the left
push di
push bx
mov ax, 3
push ax
mov ax, 1
push ax
mov ax, 15
push ax
call fillbackrect

; white edge on the right
mov ax, di
add ax, dx
sub ax, 3
push ax
push bx
mov ax, 3
push ax
mov ax, 1
push ax
mov ax, 15
push ax
call fillbackrect

inc si
cmp si, 80 ; 80 rows, up to row 166
jae liveRoadDone
jmp liveRowLoop
liveRoadDone:
pop di
pop si
pop dx
pop cx
pop bx
pop ax
ret

; ----------------------------------------------------------
; drawlivedashes (element 3)
; The white dashes of the two lane lines. A dash is 3 metres long and there
; is one every 10 metres. They move towards the player when the car moves
; (dashoff). A point z (in 1/64 metre) in front of the car is drawn
; 14336 / z rows below the horizon. Dashes closer than 3 metres are cut at
; the bonnet. For every dash it finds the first row and the number of rows
; and lets drawdashrows draw them.
; Parameters: none (uses dashoff)
; Called from: renderframe
; All registers are saved and restored.
; ----------------------------------------------------------
drawlivedashes:
push ax
push bx
push cx
push dx
push si
push di
xor di, di ; DI = number of the dash * 640
liveDashLoop:
mov ax, di
sub ax, [dashoff] ; near end of the dash (signed)
mov bx, ax
add bx, 192 ; far end of the dash
cmp bx, 192
jle nextLiveDash ; the dash is behind the car, skip it
cmp ax, 192
jge dashCutDone
mov ax, 192 ; cut it at the bonnet
dashCutDone:
mov cx, ax
mov ax, 14336
xor dx, dx
div cx ; row of the near end
mov si, ax ; keep the row of the near end
mov ax, 14336
xor dx, dx
div bx ; row of the far end
mov cx, si
sub cx, ax
inc cx ; CX = number of rows
mov si, ax ; SI = first row (the far end is higher up)
call drawdashrows
nextLiveDash:
add di, 640
cmp di, 7680
jb liveDashLoop
pop di
pop si
pop dx
pop cx
pop bx
pop ax
ret

; ----------------------------------------------------------
; drawdashrows
; Draws some rows of one dash on both lane lines (at lane positions 8 and
; 24). The dash is wider on the lower rows, because they are closer.
; Parameters: SI = first row (counted below the horizon), CX = number of rows
; Called from: drawlivedashes
; All registers are saved and restored.
; ----------------------------------------------------------
drawdashrows:
push ax
push bx
push cx
push dx
push si
push di
dashRowStart:
mov bx, si
add bx, 7 ; width of a lane on this row
push cx
mov cl, 4
mov ax, si
shr ax, cl
inc ax
mov dx, ax ; DX = half width of the dash
pop cx
mov di, 8 ; first lane line is at 8, the second at 24
dashSideLoop:
mov ax, di
sub ax, [lanepos]
call lanetopixels
add ax, 160
sub ax, dx ; left end of the dash
push ax
mov ax, si
add ax, 87
push ax
mov ax, dx
add ax, ax
push ax
mov ax, 1
push ax
mov ax, 15
push ax
call fillbackrect
add di, 16
cmp di, 40
jb dashSideLoop
inc si
dec cx
jz dashRowsDone
jmp dashRowStart
dashRowsDone:
pop di
pop si
pop dx
pop cx
pop bx
pop ax
ret

; ----------------------------------------------------------
; drawlivecars (element 4)
; Draws the 6 cars as boxes with a window and two tail lights. The size and
; the place of a car come from its distance (carz). A car is drawn only when
; it is far enough for a proper car (about 25 metres) and not closer than
; 1 metre. Small cars are drawn without window and lights.
; Parameters: none (uses carz, carlane, carcol and lanepos)
; Called from: renderframe
; All registers are saved and restored.
; ----------------------------------------------------------
drawlivecars:
push ax
push bx
push cx
push dx
push si
push di
xor di, di ; DI = number of the car
carDrawLoop:
mov si, di
shl si, 1
mov ax, [carz+si]
cmp ax, 64 ; closer than 1 metre, do not draw it
jge carDistanceOk
jmp carNext
carDistanceOk:
mov bx, ax
mov ax, 14336
xor dx, dx
div bx ; AX = rows below the horizon
cmp ax, 9 ; cars are drawn from about 25 metres
jae carRowsOk
jmp carNext
carRowsOk:
; size and place of the car
mov [carRows], ax
add ax, 7
mov bx, ax
mov [laneWidth], ax ; width of a lane on this row
mov al, [carlane+di]
mov ah, 0
mov cl, 4
shl ax, cl ; lane number * 16
sub ax, [lanepos] ; position of the car compared to the camera
call lanetopixels
add ax, 160 ; x of the centre of the car
mov [carCenter], ax
mov ax, [laneWidth]
mov cx, ax
add ax, ax
add ax, cx
shr ax, 1
shr ax, 1 ; width is 3/4 of a lane
mov [carWidth], ax
mov cx, ax
shr ax, 1
shr cx, 1
shr cx, 1
shr cx, 1
add ax, cx ; height is width * 5 / 8
cmp ax, 2
jae carHeightOk
mov ax, 2
carHeightOk:
mov [carHeight], ax
mov ax, [carWidth]
shr ax, 1
mov bx, [carCenter]
sub bx, ax
mov [carLeft], bx ; left edge
mov ax, [carRows]
add ax, 87
sub ax, [carHeight]
mov [carTop], ax ; top edge

; body of the car
push word [carLeft]
push word [carTop]
push word [carWidth]
push word [carHeight]
mov al, [carcol+di]
mov ah, 0
push ax
call fillbackrect

cmp word [carWidth], 12 ; small cars have no details
jae carDetails
jmp carNext
; window of the car
carDetails:
mov ax, [carWidth]
mov cl, 3
shr ax, cl
mov bx, [carLeft]
add bx, ax
push bx
mov bx, [carTop]
inc bx
push bx
add ax, ax
mov bx, [carWidth]
sub bx, ax
push bx
mov ax, [carHeight]
mov cl, 2
shr ax, cl
inc ax
push ax
xor ax, ax
push ax
call fillbackrect

; tail lights: first their size and place
mov ax, [carWidth]
mov cl, 3
shr ax, cl
inc ax
mov [lightWidth], ax
mov ax, [carHeight]
mov cl, 2
shr ax, cl
inc ax
mov [lightHeight], ax
mov bx, [carTop]
add bx, [carHeight]
sub bx, ax
dec bx
mov [lightY], bx

; left light
mov ax, [carLeft]
inc ax
push ax
push word [lightY]
push word [lightWidth]
push word [lightHeight]
mov ax, 12
push ax
call fillbackrect

; right light
mov ax, [carLeft]
add ax, [carWidth]
dec ax
sub ax, [lightWidth]
push ax
push word [lightY]
push word [lightWidth]
push word [lightHeight]
mov ax, 12
push ax
call fillbackrect

carNext:
inc di
cmp di, 6
jae carsDone
jmp carDrawLoop
carsDone:
pop di
pop si
pop dx
pop cx
pop bx
pop ax
ret

; ----------------------------------------------------------
; restorebonnet
; The road and the cars were drawn over the whole width of the screen, so
; this copies the bonnet (only inside its curve, from bonnetSpans) and the
; whole dashboard back from the background buffer to the back buffer.
; Parameters: none
; Called from: renderframe and renderparking
; All registers are saved and restored.
; ----------------------------------------------------------
restorebonnet:
push ax
push bx
push cx
push si
push di
push ds
push es
mov ax, [bgseg]
mov bx, [backseg]
mov ds, ax
mov es, bx
mov bx, bonnetSpans
mov di, 45760 ; start of row 143
cld
bonnetRowLoop:
mov ax, [cs:bx]
mov cx, [cs:bx+2]
add ax, di
mov si, ax
push di
mov di, ax
rep movsb
pop di
add di, 320
add bx, 4
cmp di, 53440 ; row 167 is where the dashboard starts
jb bonnetRowLoop
mov si, 53440
mov di, 53440
mov cx, 5280 ; 33 rows of the dashboard
rep movsw
pop es
pop ds
pop di
pop si
pop cx
pop bx
pop ax
ret

; ----------------------------------------------------------
; drawwheeltop (element 8)
; The top of the steering wheel ring is above the dashboard, so it has to be
; drawn again over the road. It draws black one-row spans taken from the
; table wheelRingSpans (rows 137 to 166).
; Parameters: none
; Called from: renderframe and renderparking
; All registers are saved and restored.
; ----------------------------------------------------------
drawwheeltop:
push ax
push dx
push si
mov si, wheelRingSpans
mov dx, 137 ; first row of the wheel
wheelSpanLoop:
mov ax, [si+2]
cmp ax, 0 ; is there a first part on this row?
je secondSpan
push word [si]
push dx
push ax
mov ax, 1
push ax
xor ax, ax
push ax
call fillbackrect
secondSpan:
mov ax, [si+6]
cmp ax, 0
je nextSpanRow
push word [si+4]
push dx
push ax
mov ax, 1
push ax
xor ax, ax
push ax
call fillbackrect
nextSpanRow:
add si, 8
inc dx
cmp dx, 167
jb wheelSpanLoop
pop si
pop dx
pop ax
ret

; ----------------------------------------------------------
; drawhud (elements 1, 2, 6 and 7)
; Draws the things that change while playing, in the back buffer:
; distance and score, speed, fuel bar, time bar and the crash text.
; Every part first clears its old picture with a box of the right colour.
; Parameters: none
; Called from: renderframe and drawparkhud
; All registers are saved and restored.
; ----------------------------------------------------------
drawhud:
push ax
push bx
push cx
push dx
push si

; distance and score: first clear the old text with a sky coloured box
mov ax, 32
xor bx, bx
mov cx, 160
mov dx, 16
mov si, 11
call backrect

mov si, textDist ; DIST
mov ax, 32
xor bx, bx
mov dx, 15
call printstring
mov ax, [dist]
mov bx, 72
xor cx, cx
mov dx, 15
mov si, 1
call printnumber
mov si, textOf ; / 1000 m
mov ax, [numend]
xor bx, bx
mov dx, 15
call printstring

mov si, textScore ; SCORE
mov ax, 32
mov bx, 8
mov dx, 14
call printstring
mov ax, [score]
mov bx, 80
mov cx, 8
mov dx, 14
mov si, 1
call printnumber

; speed: clear the old number, yellow when going forward
mov ax, 112
mov bx, 176
mov cx, 24
mov dx, 8
xor si, si
call backrect
mov ax, [speed]
mov dx, 14
cmp byte [revflag], 0
je speedNumber
; reversing: the speed is red and an R is shown
mov ax, 8
mov dx, 12
push ax
push dx
mov si, textRev
mov ax, 100
mov bx, 176
call printstring
pop dx
pop ax
speedNumber:
mov bx, 112
mov cx, 176
mov si, 3
call printnumber

; fuel bar: an empty bar, then the green part on top
mov ax, 177
mov bx, 180
mov cx, 58
mov dx, 8
xor si, si
call backrect
mov ax, [fuel]
xor dx, dx
mov bx, 60
div bx ; AX = width of the green part
cmp ax, 0
je timeBar
mov si, 10
cmp word [fuel], 696 ; less than 20% fuel?
jae fuelGreen
mov si, 12 ; red when the fuel is low
fuelGreen:
mov cx, ax
mov ax, 177
mov bx, 180
mov dx, 8
call backrect

; time bar: an empty bar with round ends, then the red part on top
timeBar:
mov ax, 9
mov bx, 21
mov cx, 5
mov dx, 119
xor si, si
call backrect
mov ax, 10
mov bx, 20
mov cx, 3
mov dx, 1
call backrect
mov ax, 10
mov bx, 140
call backrect
mov ax, [timeleft]
xor dx, dx
mov bx, 17
div bx ; AX = height of the red part
cmp ax, 0
je crashText
mov cx, 140
sub cx, ax
mov bx, cx
mov dx, ax
mov ax, 9
mov cx, 5
mov si, 12 ; red part of the bar
call backrect
mov ax, 10
mov bx, 140
mov cx, 3
mov dx, 1
call backrect

; crash text
crashText:
cmp word [crashtimer], 0
je hudDone
mov ax, 116
mov bx, 56
mov cx, 88
mov dx, 16
xor si, si
call backrect
mov si, textCrash
mov ax, 120
mov bx, 60
mov dx, 12
call printstring
hudDone:
pop si
pop dx
pop cx
pop bx
pop ax
ret

; ----------------------------------------------------------
; renderframe
; Makes one complete frame: copies the background buffer to the back buffer,
; draws everything that moves on top of it and then shows the back buffer
; on the screen. The order matters, later things cover earlier things.
; Parameters: none
; Called from: runhighway (game loop), once per frame
; All registers are saved and restored.
; ----------------------------------------------------------
renderframe:
push ax
push bx
push cx
push si
push di
push ds
push es
; start with the background picture
mov ax, [bgseg]
mov bx, [backseg]
mov ds, ax
mov es, bx
xor si, si
xor di, di
mov cx, 32000
cld
rep movsw
pop es
pop ds
push ds
push es
call drawliveroad ; road and white edges
call drawlivedashes ; lane lines
call drawlivecars ; traffic
call restorebonnet ; bonnet and dashboard
call drawwheeltop ; steering wheel
call drawhud ; numbers and bars
call flipscreen ; show the frame
pop es
pop ds
pop di
pop si
pop cx
pop bx
pop ax
ret

; ----------------------------------------------------------
; showendscreen
; Shows a box with the reason why the level ended (level complete, time is
; up or out of fuel), the score and "PRESS ANY KEY". It ignores the keyboard
; for about 1.5 seconds so a key that is still pressed does not close it,
; then it waits for a key.
; Parameters: none (uses state and score)
; Called from: runhighway and runparking, when state is not 0
; All registers are saved and restored.
; ----------------------------------------------------------
showendscreen:
push ax
push bx
push cx
push dx
push si
push di
; black box with a white border
mov ax, 60
mov bx, 60
mov cx, 200
mov dx, 52
xor si, si
call backrect
; white border, four thin boxes
mov si, 15
mov ax, 60
mov bx, 60
mov cx, 200
mov dx, 1
call backrect
mov bx, 111
call backrect
mov bx, 60
mov cx, 1
mov dx, 52
call backrect
mov ax, 259
call backrect

; message of the end state
mov bl, [state]
mov bh, 0
mov di, bx
shl bx, 1
mov si, [endMsgTable+bx]
mov ax, [endXTable+bx]
mov bx, 68
mov dl, [endColorTable+di]
mov dh, 0
call printstring

; SCORE and the number
mov si, textScore
mov ax, 104
mov bx, 82
mov dx, 14
call printstring
mov ax, [score]
mov bx, 152
mov cx, 82
mov dx, 14
mov si, 1
call printnumber

mov si, textKey ; PRESS ANY KEY
mov ax, 108
mov bx, 96
mov dx, 7
call printstring
call flipscreen

mov cx, 36 ; ignore keys for about 1.5 seconds (36 frames)
waitFrames:
call waitframe
loop waitFrames
mov byte [anykey], 0
waitKey:
cmp byte [anykey], 0 ; wait until a key is pressed
je waitKey
pop di
pop si
pop dx
pop cx
pop bx
pop ax
ret

; ----------------------------------------------------------
; start (main program of phase 2)
; Sets up the two buffers, draws the static screen once with the phase 1
; routines and saves it as the background, takes over the keyboard and the
; timer, then runs the game loop: one round of the loop is one frame.
; When the game ends the old interrupts are given back and we go back to
; text mode.


; Everything above this line is the code of phase 1 and phase 2 (the main
; program of phase 2 is now the subroutine runhighway, see below).
; The parking level has its own world: distances are in 1/16 metre. The car
; is a box 32 wide and 61 long around its position (parkx, parkz): parkx is
; how far the car is to the right of the middle of the bay and parkz is how
; far it has driven into the lot. The bay is 48 wide (x from -24 to 24) and
; 88 long (z from 112 to 200).
; Keys in the parking level: up arrow, space and down arrow work as in the
; highway, left and right steer while the car is moving, Esc = menu.
parkx:
dw 0 ; car position: how far to the right of the middle of the bay (1/16 m)
parkz:
dw 0 ; car position: how far the car has driven into the lot (1/16 m)
oldparkx:
dw 0 ; position before the last move, used to undo a move that touches something
oldparkz:
dw 0
parkacc:
dw 0 ; 1/64 metre accumulator, 4 units are one step of 1/16 metre
parkhit:
db 0 ; 1 if the car touches something
minDistance:
dw 0 ; distance to the nearest object (1/16 m)
boxLeft:
dw 0 ; box of the car: left, right, rear and front
boxRight:
dw 0
boxRear:
dw 0
boxFront:
dw 0
parkedColor:
db 0 ; colour of the parked car that is being drawn

; texts of the parking level and of the menu, every text ends with 0
textParking:
db 'PARKING - LEVEL 2', 0
textSensor:
db 'SENSOR ', 0
textDot:
db '.', 0
textMeters:
db ' m', 0
textTitle:
db 'DR. DRIVING LITE', 0
textSubtitle:
db 'COAL FINAL PROJECT', 0
textOption1:
db '1 - HIGHWAY', 0
textOption2:
db '2 - PARKING', 0
textQuit:
db 'ESC - QUIT', 0

; background of the parking lot: sky, green strip and asphalt
; (x, y, width, height, colour), the list ends with 0xFFFF
parkBackgroundRects:
dw 0, 0, 320, 67, 11
dw 0, 67, 320, 21, 10
dw 0, 88, 320, 112, 8
dw 0xFFFF

; objects of the parking lot: x0, x1, z0, z1, kind, colour
; kind 0 = parked car, kind 1 = cone (sorted from far to near)
parkObjects:
dw -60, -28, 360, 424, 0, 4 ; far red car
dw -68, -36, 112, 176, 0, 15 ; white car left of the bay
dw 36, 68, 112, 176, 0, 4 ; red car right of the bay
dw -30, -24, 111, 117, 1, 0 ; left cone
dw 24, 30, 111, 117, 1, 0 ; right cone
parkObjectsEnd:

; ----------------------------------------------------------
; sidetopixels
; Turns a side distance in the parking lot into pixels, as seen from the car.
; The answer is distance * rows / 20, so objects that are far away (few rows
; below the horizon) come closer to the middle of the screen.
; It works with negative distances too.
; Parameters: AX = signed side distance (1/16 metre), BX = rows below the horizon
; Returns: AX = signed distance in pixels from the middle of the screen
; Called from: drawbay and drawparkscene
; Only AX is changed.
; ----------------------------------------------------------
sidetopixels:
push cx
push dx
push si
xor si, si
cmp ax, 0
jge sideMultiply
neg ax
mov si, 1
sideMultiply:
mul bx
mov cx, 20
xor dx, dx
div cx
cmp si, 0
je sideDone
neg ax
sideDone:
pop si
pop dx
pop cx
ret

; ----------------------------------------------------------
; clearkeys
; Sets all the key flags, the lane requests, anykey and tickflag to 0, so
; a key that was pressed before the level is not used by the level.
; Parameters: none
; Called from: runhighway and runparking, before the level starts
; All registers are saved and restored.
; ----------------------------------------------------------
clearkeys:
push ax
xor ax, ax
mov [kup], al
mov [kdown], al
mov [kspace], al
mov [kleft], al
mov [kright], al
mov [kesc], al
mov [pendleft], al
mov [pendright], al
mov [anykey], al
mov [tickflag], al
pop ax
ret

; ----------------------------------------------------------
; flushkeys
; Throws away all keys that are waiting in the BIOS keyboard buffer.
; INT 16h service 1 tells if a key is waiting and service 0 takes it out.
; Parameters: none
; Called from: start (menu), so an old key press is not used as a menu choice
; All registers are saved and restored.
; ----------------------------------------------------------
flushkeys:
push ax
flushLoop:
mov ah, 1
int 0x16
jz flushDone
mov ah, 0
int 0x16
jmp flushLoop
flushDone:
pop ax
ret

; ----------------------------------------------------------
; drawmenu
; Draws the start screen and shows it: a black screen, an orange band on top
; and at the bottom, two gray boxes with the options, and the texts.
; Parameters: none
; Called from: start (menu)
; All registers are saved and restored.
; ----------------------------------------------------------
drawmenu:
push ax
push bx
push cx
push dx
push si
xor ax, ax ; black screen
xor bx, bx
mov cx, 320
mov dx, 200
xor si, si
call backrect
mov dx, 48 ; orange band on top
mov si, 6
call backrect
mov bx, 184 ; orange band at the bottom
mov dx, 16
call backrect
mov ax, 70 ; box of option 1
mov bx, 70
mov cx, 180
mov dx, 28
mov si, 8
call backrect
mov bx, 110 ; box of option 2
call backrect

mov si, textTitle ; title
mov ax, 96
mov bx, 16
mov dx, 15
call printstring
mov si, textSubtitle
mov ax, 88
mov bx, 32
mov dx, 15
call printstring
mov si, textOption1 ; option 1
mov ax, 116
mov bx, 80
mov dx, 14
call printstring
mov si, textOption2 ; option 2
mov ax, 116
mov bx, 120
mov dx, 14
call printstring
mov si, textQuit ; how to quit
mov ax, 120
mov bx, 160
mov dx, 7
call printstring
call flipscreen
pop si
pop dx
pop cx
pop bx
pop ax
ret

; ----------------------------------------------------------
; drawparkedcar
; Draws a parked car as a box with a window and two tail lights. Small cars
; (less than 8 pixels wide) are only a box.
; Parameters (in variables): carLeft and carTop = top left corner,
; carWidth and carHeight = size, parkedColor = colour of the body
; Called from: drawparkscene
; All registers are saved and restored.
; ----------------------------------------------------------
drawparkedcar:
push ax
push bx
push cx
; body of the car
push word [carLeft]
push word [carTop]
push word [carWidth]
push word [carHeight]
mov al, [parkedColor]
mov ah, 0
push ax
call fillbackrect
cmp word [carWidth], 8 ; small cars have no details
jae parkedDetails
jmp parkedDone
; window
parkedDetails:
mov ax, [carWidth]
mov cl, 3
shr ax, cl ; inset = width / 8
mov bx, [carLeft]
add bx, ax
push bx
mov bx, [carTop]
inc bx
push bx
add ax, ax
mov bx, [carWidth]
sub bx, ax
push bx
mov ax, [carHeight]
mov cl, 2
shr ax, cl
inc ax
push ax
xor ax, ax
push ax
call fillbackrect

; tail lights: their size and place
mov ax, [carWidth]
mov cl, 3
shr ax, cl
inc ax
mov [lightWidth], ax
mov ax, [carHeight]
mov cl, 2
shr ax, cl
inc ax
mov [lightHeight], ax
mov bx, [carTop]
add bx, [carHeight]
sub bx, ax
dec bx
mov [lightY], bx

; left light
mov ax, [carLeft]
inc ax
push ax
push word [lightY]
push word [lightWidth]
push word [lightHeight]
mov ax, 12
push ax
call fillbackrect

; right light
mov ax, [carLeft]
add ax, [carWidth]
dec ax
sub ax, [lightWidth]
push ax
push word [lightY]
push word [lightWidth]
push word [lightHeight]
mov ax, 12
push ax
call fillbackrect
parkedDone:
pop cx
pop bx
pop ax
ret

; ----------------------------------------------------------
; drawcone
; Draws a traffic cone as four bands, every band a little narrower than the
; one below. The second band is white, the other three are orange.
; Parameters (in variables): carCenter = x of the middle of the cone,
; carRows = rows below the horizon of the foot of the cone
; Called from: drawparkscene
; All registers are saved and restored.
; ----------------------------------------------------------
drawcone:
push ax
push bx
push cx
push dx
push di
mov ax, [carRows]
mov bx, ax
add ax, ax
add ax, bx
mov cl, 3
shr ax, cl ; width = 3 * rows / 8
cmp ax, 2 ; at least 2 pixels wide
jae coneWidthOk
mov ax, 2
coneWidthOk:
mov [carWidth], ax
mov ax, [carRows]
shr ax, 1 ; height = rows / 2
cmp ax, 4 ; at least 4 pixels high
jae coneHeightOk
mov ax, 4
coneHeightOk:
mov cl, 2
shr ax, cl ; height of one band
mov [carHeight], ax
xor di, di ; DI = number of the band, from the bottom
; top of this band, then its width and its left edge
coneBandLoop:
mov ax, [carHeight]
mov cx, di
inc cx
mul cx
mov bx, [carRows]
add bx, 87
sub bx, ax
mov [lightY], bx
mov ax, [carWidth]
mov cl, 2
shr ax, cl
mul di
mov bx, [carWidth]
sub bx, ax
mov [lightWidth], bx
shr bx, 1
mov ax, [carCenter]
sub ax, bx
push ax
push word [lightY]
push word [lightWidth]
push word [carHeight]
mov ax, 6 ; orange
cmp di, 1
jne coneColorSet
mov ax, 15 ; white stripe (second band)
coneColorSet:
push ax
call fillbackrect
inc di
cmp di, 4
jb coneBandLoop
pop di
pop dx
pop cx
pop bx
pop ax
ret

; ----------------------------------------------------------
; drawletterp
; Draws the white letter P of the bay with 4 rectangles: the vertical bar, the
; top bar, the middle bar and the right side of the loop. The size of the
; letter depends on the rows, so it gets smaller when it is far away.
; Parameters (in variables): carCenter = x of the middle of the letter,
; carRows = rows below the horizon
; Called from: drawbay
; All registers are saved and restored.
; ----------------------------------------------------------
drawletterp:
push ax
push bx
push cx
push dx
push si
push di
mov ax, [carRows]
mov cl, 3
shr ax, cl
cmp ax, 1
jae letterWidthOk
mov ax, 1
letterWidthOk:
mov si, ax ; SI = width unit
mov ax, [carRows]
mov cl, 4
shr ax, cl
cmp ax, 1
jae letterHeightOk
mov ax, 1
letterHeightOk:
mov di, ax ; DI = height unit
mov ax, si
add ax, ax
mov bx, [carCenter]
sub bx, ax ; BX = left edge of the letter
mov ax, di
mov cx, ax
add ax, ax
add ax, cx
mov dx, [carRows]
add dx, 87
sub dx, ax ; DX = top of the letter

; vertical bar
push bx
push dx
push si
mov ax, di
mov cl, 3
shl ax, cl
sub ax, di
push ax
mov ax, 15
push ax
call fillbackrect

; top bar
push bx
push dx
mov ax, si
add ax, ax
add ax, ax
push ax
push di
mov ax, 15
push ax
call fillbackrect

; middle bar
push bx
mov ax, di
mov cx, ax
add ax, ax
add ax, cx
add ax, dx
push ax
mov ax, si
add ax, ax
add ax, ax
push ax
push di
mov ax, 15
push ax
call fillbackrect

; right side of the loop of the P
mov ax, si
mov cx, ax
add ax, ax
add ax, cx
add ax, bx
push ax
push dx
push si
mov ax, di
add ax, ax
add ax, ax
push ax
mov ax, 15
push ax
call fillbackrect
pop di
pop si
pop dx
pop cx
pop bx
pop ax
ret

; ----------------------------------------------------------
; drawbay
; Draws the green parking bay on the ground, row by row, as seen from the
; car, and the letter P in the middle of it. Distances are in 1/16 metre and
; the rows below the horizon are 3584 / distance. The far edge of the bay
; is at z = 200 and the near edge at z = 112. The near edge is cut at row 79
; (where the bonnet starts) and a bay that is behind the car is not drawn.
; Parameters: none (uses parkx and parkz)
; Called from: drawparkscene
; All registers are saved and restored.
; ----------------------------------------------------------
drawbay:
push ax
push bx
push cx
push dx
push si
push di
mov ax, 200
sub ax, [parkz] ; distance of the far edge
cmp ax, 24
jge bayFarOk
jmp bayDone ; the bay is behind the car
bayFarOk:
mov bx, ax
mov ax, 3584
xor dx, dx
div bx ; rows of the far edge
mov si, ax
cmp si, 79
jbe bayNearEdge
jmp bayDone
bayNearEdge:
mov ax, 112 ; near edge of the bay
sub ax, [parkz]
cmp ax, 24
jge bayNearOk
mov ax, 24 ; never closer than 24
bayNearOk:
mov bx, ax
mov ax, 3584
xor dx, dx
div bx
mov di, ax
cmp di, 79
jbe bayRowLoop
mov di, 79 ; the bonnet starts here
; one row of the bay: left edge, width and y
bayRowLoop:
mov bx, si
mov ax, -24 ; left side of the bay
sub ax, [parkx]
call sidetopixels
add ax, 160
mov cx, ax
mov ax, 24 ; right side of the bay
sub ax, [parkx]
call sidetopixels
add ax, 160
sub ax, cx
mov dx, ax
mov ax, si
add ax, 87
push cx
push ax
push dx
mov ax, 1
push ax
mov ax, 2 ; green
push ax
call fillbackrect
inc si
cmp si, di
jbe bayRowLoop
; the letter P in the middle of the bay
mov ax, 156
sub ax, [parkz]
cmp ax, 24
jl bayDone
mov bx, ax
mov ax, 3584
xor dx, dx
div bx
cmp ax, 79
ja bayDone
mov [carRows], ax
mov bx, ax
xor ax, ax
sub ax, [parkx]
call sidetopixels
add ax, 160
mov [carCenter], ax
call drawletterp
bayDone:
pop di
pop si
pop dx
pop cx
pop bx
pop ax
ret

; ----------------------------------------------------------
; drawparkscene
; Draws the bay and then the parked cars and the cones, from far to near
; (the table parkObjects is sorted that way). For every object it finds the
; rows below the horizon from its distance (never closer than 24), and draws
; it as a car or as a cone.
; Parameters: none (uses the table parkObjects)
; Called from: renderparking
; All registers are saved and restored.
; ----------------------------------------------------------
drawparkscene:
push ax
push bx
push cx
push dx
push si
call drawbay ; the bay first
; SI = object, every object takes 12 bytes
mov si, parkObjects
objectLoop:
mov ax, [si+4]
sub ax, [parkz]
cmp ax, 24 ; never closer than 24
jge objectDistanceOk
mov ax, 24
objectDistanceOk:
mov bx, ax
mov ax, 3584
xor dx, dx
div bx ; AX = rows below the horizon
mov [carRows], ax
mov bx, ax
cmp word [si+8], 0 ; kind of the object: 0 = car, 1 = cone
jne coneObject
; parked car: left edge and width
mov ax, [si]
sub ax, [parkx]
call sidetopixels
add ax, 160
mov [carLeft], ax
mov ax, [si+2]
sub ax, [parkx]
call sidetopixels
add ax, 160
sub ax, [carLeft]
mov [carWidth], ax
mov ax, [carRows]
mov cx, ax
shr cx, 1
shr cx, 1
shr cx, 1
add ax, cx ; height = rows + rows / 8
mov [carHeight], ax
mov cx, [carRows]
add cx, 87
sub cx, ax
mov [carTop], cx
mov ax, [si+10]
mov [parkedColor], al
call drawparkedcar
jmp nextObject
; cone: x of its middle
coneObject:
mov ax, [si]
add ax, 3
sub ax, [parkx]
call sidetopixels
add ax, 160
mov [carCenter], ax
call drawcone
nextObject:
add si, 12 ; next object
cmp si, parkObjectsEnd
jae sceneDone
jmp objectLoop
sceneDone:
pop si
pop dx
pop cx
pop bx
pop ax
ret

; ----------------------------------------------------------
; checkobjects
; Compares the box of the car with every object of the table parkObjects.
; For each object it works out the gap in x and in z (a negative gap means
; they overlap). If both gaps are negative the car touches the object and
; parkhit is set to 1. Otherwise the larger gap is the distance to the object.
; The smallest distance of all the objects is left in minDistance (1/16 m).
; Parameters: none (uses parkx and parkz)
; Called from: updateparking
; All registers are saved and restored.
; ----------------------------------------------------------
checkobjects:
push ax
push bx
push cx
push si
mov byte [parkhit], 0
mov word [minDistance], 9999
; box of the car: 32 wide and 61 long
mov ax, [parkx]
sub ax, 16 ; left side
mov [boxLeft], ax
add ax, 32 ; right side
mov [boxRight], ax
mov ax, [parkz]
sub ax, 37 ; rear
mov [boxRear], ax
add ax, 61 ; front
mov [boxFront], ax
mov si, parkObjects
; gap in x between the car and this object (negative = overlap)
objectCheckLoop:
mov ax, [si]
sub ax, [boxRight]
mov bx, [boxLeft]
sub bx, [si+2]
cmp bx, ax
jle measureZ
mov ax, bx
; gap in z, the same way
measureZ:
mov bx, [si+4]
sub bx, [boxFront]
mov cx, [boxRear]
sub cx, [si+6]
cmp cx, bx
jle checkOverlap
mov bx, cx
; overlap in x and in z means the car touches the object
checkOverlap:
cmp ax, 0
jge largerGap
cmp bx, 0
jge largerGap
mov byte [parkhit], 1 ; touching
jmp nextObjectCheck
; not touching: the larger gap is the distance to this object
largerGap:
cmp bx, ax
jle nearestCheck
mov ax, bx
; keep the smallest distance of all the objects
nearestCheck:
cmp ax, [minDistance]
jge nextObjectCheck
mov [minDistance], ax
nextObjectCheck:
add si, 12
cmp si, parkObjectsEnd
jb objectCheckLoop
pop si
pop cx
pop bx
pop ax
ret

; ----------------------------------------------------------
; initparking
; Start values of the parking level: the score is 1000 and the car starts a
; little to the left of the bay, at the beginning of the lot.
; Parameters: none
; Called from: runparking, after initgame (initgame must be called first)
; ----------------------------------------------------------
initparking:
mov word [score], 1000
mov word [parkx], -30
mov word [parkz], 0
mov word [parkacc], 0
ret

; ----------------------------------------------------------
; updateparking
; One frame of the parking level: speed (at most 15 km/h), reverse, moving
; the car in steps of 1/16 metre, steering (only while the car is moving),
; keeping the car inside the lot, touching objects (the move is undone, the
; car stops and carcrash is called), time, fuel and the check if the car is
; parked inside the bay.
; Parameters: none
; Called from: runparking, once per frame
; All registers are saved and restored.
; ----------------------------------------------------------
updateparking:
push ax
push bx
push cx
push dx
push si
inc word [framecnt]

; speed: space brakes, up arrow accelerates, else the car slows down
mov ax, [speed]
cmp byte [kspace], 0
je parkCheckUp
cmp ax, 2
jae parkBrake
xor ax, ax
jmp parkSaveSpeed
parkBrake:
sub ax, 2
jmp parkSaveSpeed
parkCheckUp:
cmp byte [kup], 0
je parkCoast
cmp ax, 15 ; top speed in the parking lot is 15 km/h
jae parkSaveSpeed
inc ax
jmp parkSaveSpeed
parkCoast:
test word [framecnt], 1 ; slow down on every second frame
jnz parkSaveSpeed
cmp ax, 0
je parkSaveSpeed
dec ax
parkSaveSpeed:
mov [speed], ax

; reverse works only when the car is standing still
mov byte [revflag], 0
cmp ax, 0
jne parkMove
cmp byte [kdown], 0
je parkMove
cmp byte [kup], 0
jne parkMove
mov byte [revflag], 1

; move the car, first remember where it was
parkMove:
mov cx, [parkx]
mov [oldparkx], cx
mov cx, [parkz]
mov [oldparkz], cx
cmp byte [revflag], 0
jne parkReverseStep
mov bx, ax ; BX = speed * 3 / 4 (units of 1/64 metre)
add bx, ax
add bx, ax
shr bx, 1
shr bx, 1
jmp parkAddStep
parkReverseStep:
mov bx, 6
parkAddStep:
add [parkacc], bx
parkStepLoop:
cmp word [parkacc], 4 ; 4 units of 1/64 metre are one step of 1/16 metre
jb parkSteer
sub word [parkacc], 4
cmp byte [revflag], 0
jne parkBackward
inc word [parkz] ; forward
jmp parkStepLoop
parkBackward:
dec word [parkz] ; backward
jmp parkStepLoop
; steer only while the car is moving
parkSteer:
cmp word [speed], 0
jne parkSteerLeft
cmp byte [revflag], 0
je parkLimits
parkSteerLeft:
cmp byte [kleft], 0
je parkSteerRight
dec word [parkx]
parkSteerRight:
cmp byte [kright], 0
je parkLimits
inc word [parkx]
; stay inside the lot
parkLimits:
cmp word [parkx], -100
jge parkLimitRight
mov word [parkx], -100
parkLimitRight:
cmp word [parkx], 100
jle parkLimitBack
mov word [parkx], 100
parkLimitBack:
cmp word [parkz], 0
jge parkLimitFront
mov word [parkz], 0
parkLimitFront:
cmp word [parkz], 330
jle parkTouch
mov word [parkz], 330

; does the car touch something?
parkTouch:
call checkobjects
cmp byte [parkhit], 0
je parkTime
mov ax, [oldparkx] ; undo the move
mov [parkx], ax
mov ax, [oldparkz]
mov [parkz], ax
mov word [speed], 0
cmp word [crashtimer], 0
jne parkAfterCrash
call carcrash ; lose points and fuel (only once per crash)
parkAfterCrash:
call checkobjects ; distance from the old place

; time, crash text and fuel
parkTime:
dec word [timeleft]
cmp word [crashtimer], 0
je parkFuelSpeed
dec word [crashtimer]
parkFuelSpeed:
mov ax, [speed]
cmp byte [revflag], 0
je parkFuelAdd
mov ax, 8 ; reversing burns fuel like 8 km/h
parkFuelAdd:
add [fuelacc], ax
parkFuelLoop:
cmp word [fuelacc], 34
jb parkedCheck
sub word [fuelacc], 34
dec word [fuel]
jnz parkFuelLoop

; is the car standing completely inside the bay?
parkedCheck:
cmp word [speed], 0
jne parkTimeCheck
cmp byte [revflag], 0
jne parkTimeCheck
mov ax, [parkx]
sub ax, 16
cmp ax, -24 ; left side of the bay
jl parkTimeCheck
mov ax, [parkx]
add ax, 16
cmp ax, 24 ; right side of the bay
jg parkTimeCheck
mov ax, [parkz]
sub ax, 37
cmp ax, 112 ; rear end of the bay
jl parkTimeCheck
mov ax, [parkz]
add ax, 24
cmp ax, 200 ; front end of the bay
jg parkTimeCheck
mov byte [state], 1 ; parked: level complete
add word [score], 500 ; bonus for parking
jmp parkDone
parkTimeCheck:
cmp word [timeleft], 0
jne parkFuelCheck
mov byte [state], 2 ; time is up
jmp parkDone
parkFuelCheck:
cmp word [fuel], 0
jne parkDone
mov byte [state], 3 ; out of fuel
parkDone:
pop si
pop dx
pop cx
pop bx
pop ax
ret

; ----------------------------------------------------------
; drawparkhud
; The hud of the parking level. It calls drawhud (speed, fuel bar, time bar and
; crash text), removes the highway text, and draws the banner with the level
; name, the score, the sensor reading in metres (SENSOR 0.8 m) and the 8
; segments of the sensor.
; Parameters: none
; Called from: renderparking
; All registers are saved and restored.
; ----------------------------------------------------------
drawparkhud:
push ax
push bx
push cx
push dx
push si
push di
call drawhud ; speed, fuel bar, time bar and crash text of phase 2
mov ax, 32 ; remove the highway text
xor bx, bx
mov cx, 160
mov dx, 16
mov si, 11
call backrect

mov ax, 88 ; banner with the level name
mov bx, 1
mov cx, 144
mov dx, 14
xor si, si
call backrect
mov si, textParking
mov ax, 92
mov bx, 4
mov dx, 15
call printstring

; score
mov si, textScore
mov ax, 32
mov bx, 16
mov dx, 14
call printstring
mov ax, [score]
mov bx, 80
mov cx, 16
mov dx, 14
mov si, 1
call printnumber

; sensor reading, for example SENSOR 0.8 m
mov si, textSensor
mov ax, 112
mov bx, 127
mov dx, 15
call printstring
mov ax, [minDistance]
cmp ax, 150 ; show at most 150 units (9.4 metres)
jbe sensorClampDone
mov ax, 150
sensorClampDone:
mov bx, ax
add ax, ax
add ax, ax
add ax, bx ; AX = distance * 5
mov cl, 3
shr ax, cl ; divided by 8 = tenths of a metre
xor dx, dx
mov bx, 10
div bx ; AX = metres, DX = tenths of a metre
mov [lightWidth], dx ; keep the tenths
mov bx, 168
mov cx, 127
mov dx, 15
mov si, 1
call printnumber
; the dot and the tenths
mov si, textDot
mov ax, 176
mov bx, 127
mov dx, 15
call printstring
mov ax, [lightWidth]
mov bx, 184
mov cx, 127
mov dx, 15
mov si, 1
call printnumber
mov si, textMeters
mov ax, 192
mov bx, 127
mov dx, 15
call printstring

; DI = number of lit sensor segments
xor di, di
mov ax, [minDistance]
cmp ax, 64 ; nothing is lit when the nearest object is 4 metres or more away
jae sensorLoopStart
mov di, 64
sub di, ax
mov cl, 3
shr di, cl ; one segment for every 1/2 metre
; draw the 8 segments from left to right
sensorLoopStart:
mov word [carLeft], 120
xor si, si
sensorLoop:
xor ax, ax ; an unlit segment is black
cmp si, di
jae sensorColorSet
mov ax, 10 ; green (the first 3 segments)
cmp si, 3
jb sensorColorSet
mov ax, 14 ; yellow (the next 2)
cmp si, 5
jb sensorColorSet
mov ax, 12 ; red (the last 3)
sensorColorSet:
push word [carLeft]
mov bx, 136
push bx
mov bx, 8
push bx
mov bx, 5
push bx
push ax
call fillbackrect
add word [carLeft], 10 ; next segment
inc si
cmp si, 8
jb sensorLoop
pop di
pop si
pop dx
pop cx
pop bx
pop ax
ret

; ----------------------------------------------------------
; renderparking
; Makes one frame of the parking level, the same way as renderframe: copies the
; background to the back buffer, draws the scene, the bonnet, the wheel and the
; hud on it and shows it on the screen.
; Parameters: none
; Called from: runparking, once per frame
; All registers are saved and restored.
; ----------------------------------------------------------
renderparking:
push ax
push bx
push cx
push si
push di
push ds
push es
; start with the background picture
mov ax, [bgseg]
mov bx, [backseg]
mov ds, ax
mov es, bx
xor si, si
xor di, di
mov cx, 32000
cld
rep movsw
pop es
pop ds
push ds
push es
call drawparkscene ; bay, cars and cones
call restorebonnet ; bonnet and dashboard
call drawwheeltop ; steering wheel
call drawparkhud ; numbers, bars and sensor
call flipscreen ; show the frame
pop es
pop ds
pop di
pop si
pop cx
pop bx
pop ax
ret

; ----------------------------------------------------------
; runhighway
; The highway level (phase 2). These are the steps of the main program of
; phase 2: draw the static screen once, save it as the background, take over
; the keyboard and the timer, and repeat one frame after the other until Esc
; is pressed or the level ends. It then returns to the menu.
; Parameters: none
; Called from: start (menu, key 1)
; ----------------------------------------------------------
runhighway:
; draw the static screen once, with the routines of phase 1
mov si, backgroundRects
call drawrectlist
call drawbonnet
mov si, dashboardRects
call drawrectlist
call drawsteeringwheel
call printalltext
call savebackground ; keep it as the background

call clearkeys ; forget old key presses
call initgame ; start values of the level
call hookinterrupts ; our own keyboard and timer routines

; game loop, one round is one frame
highwayLoop:
call waitframe
cmp byte [kesc], 0 ; Esc goes back to the menu
jne highwayEnd
call updategame ; game logic of this frame
call renderframe ; draw the frame and show it
cmp byte [state], 0 ; is the level over?
je highwayLoop
call showendscreen ; show the result
; give the interrupts back
highwayEnd:
call restoreinterrupts
ret

; ----------------------------------------------------------
; runparking
; The parking level. Same steps as runhighway, but the background is the
; parking lot, the start values of the parking level are set, and every frame
; uses updateparking and renderparking. It returns to the menu when Esc is
; pressed or the level ends.
; Parameters: none
; Called from: start (menu, key 2)
; ----------------------------------------------------------
runparking:
; sky, green strip and asphalt of the parking lot
mov si, parkBackgroundRects
call drawrectlist
; the rest of the screen is the same as in the highway
call drawbonnet
mov si, dashboardRects
call drawrectlist
call drawsteeringwheel
call printalltext
call savebackground ; keep it as the background

call clearkeys ; forget old key presses
call initgame ; start values of the level
call initparking ; start values of the parking level
call hookinterrupts ; our own keyboard and timer routines

; game loop, one round is one frame
parkingLoop:
call waitframe
cmp byte [kesc], 0 ; Esc goes back to the menu
jne parkingEnd
call updateparking ; game logic of this frame
call renderparking ; draw the frame and show it
cmp byte [state], 0 ; is the level over?
je parkingLoop
call showendscreen ; show the result
; give the interrupts back
parkingEnd:
call restoreinterrupts
ret

; ----------------------------------------------------------
; start (main program of phase 3)
; Sets up the two buffers, the graphics mode and the font, then shows the menu.
; Key 1 runs the highway, key 2 runs the parking level and Esc quits.
; After a level ends the menu is shown again.
; ----------------------------------------------------------
start:
; the two buffers are placed in free memory after our 64K segment
mov ax, cs
add ax, 0x1000
mov [bgseg], ax
add ax, 0x1000
mov [backseg], ax

mov ax, 0x0013 ; graphics mode 320 x 200, 256 colours
int 0x10
; ES = CS, the strings are in our segment
push cs
pop es
call loadfont ; 8x8 font for the numbers

; show the menu and wait for a key
menuLoop:
call drawmenu
call flushkeys ; forget old key presses
menuKeyLoop:
mov ah, 0
int 0x16 ; wait for a key, the ascii code comes in AL
cmp al, '1' ; key 1: highway
je menuHighway
cmp al, '2' ; key 2: parking
je menuParking
cmp al, 27 ; Esc quits the program
je menuQuit
jmp menuKeyLoop
menuHighway:
call runhighway ; 1 = highway
jmp menuLoop
menuParking:
call runparking ; 2 = parking
jmp menuLoop
; back to text mode and exit to DOS
menuQuit:
mov ax, 0x0003
int 0x10
mov ax, 0x4c00
int 0x21
