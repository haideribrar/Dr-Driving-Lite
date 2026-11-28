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
dashRows:
dw 93, 8
dw 109, 9
dw 131, 10
dw 0xFFFF

; Element 4: two cars drawn as boxes, each one sits in its own lane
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
; Called from: drawrectlist, drawroad, drawlanedashes, drawbonnet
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
; Called from: drawgamescreen (for background, cars and dashboard lists)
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
; Called from: drawgamescreen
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
; Called from: drawgamescreen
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
; Called from: drawgamescreen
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
; Called from: drawgamescreen
; Uses putpixel for every pixel it draws.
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
; Called from: drawgamescreen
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
; Called from: start (main program)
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

start:
mov ax, 0x0013 ; graphics mode 320 x 200, 256 colours
int 0x10
push cs
pop es ; ES = CS so printalltext can find the texts
call drawgamescreen ; draw the whole screen
mov ah, 0 ; wait for any key
int 0x16
mov ax, 0x0003 ; go back to text mode
int 0x10
mov ax, 0x4c00 ; exit to DOS
int 0x21