import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:async';
import 'dart:math';

enum TetrominoType { I, O, T, S, Z, J, L } 

class Tetromino {
  final TetrominoType type;
  final Color color; 
  final List<List<bool>> shape; 

  Tetromino(this.type, this.color, this.shape);

  List<List<bool>> rotated() {
    final int rows = shape.length;
    final int cols = shape[0].length;
    List<List<bool>> newShape = List.generate(cols, (_) => List.filled(rows, false));
    for (int i = 0; i < rows; i++) {
      for (int j = 0; j < cols; j++) {
        newShape[j][rows - 1 - i] = shape[i][j];
      }
    }
    return newShape;
  }

  static List<Tetromino> getShapes() {
    return [
      Tetromino(
        TetrominoType.I,
        Colors.cyan,
        [
          [false, false, false, false],
          [true, true, true, true],
          [false, false, false, false],
          [false, false, false, false],
        ],
      ),
      Tetromino(
        TetrominoType.O,
        Colors.yellow,
        [
          [true, true],
          [true, true],
        ],
      ),
      Tetromino(
        TetrominoType.T,
        Colors.purple,
        [
          [false, true, false],
          [true, true, true],
          [false, false, false],
        ],
      ),
      Tetromino(
        TetrominoType.S,
        Colors.green,
        [
          [false, true, true],
          [true, true, false],
          [false, false, false],
        ],
      ),
      Tetromino(
        TetrominoType.Z,
        Colors.red,
        [
          [true, true, false],
          [false, true, true],
          [false, false, false],
        ],
      ),
      Tetromino(
        TetrominoType.J,
        Colors.blue,
        [
          [true, false, false],
          [true, true, true],
          [false, false, false],
        ],
      ),
      Tetromino(
        TetrominoType.L,
        Colors.orange,
        [
          [false, false, true],
          [true, true, true],
          [false, false, false],
        ],
      ),
    ];
  }
}

void main() {
  runApp(TetrisApp());
}

class TetrisApp extends StatelessWidget {
  const TetrisApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Flutter Tetris',
      theme: ThemeData.dark(),
      home: TetrisGame(),
    );
  }
}

class TetrisGame extends StatefulWidget {
  const TetrisGame({super.key});

  @override
  _TetrisGameState createState() => _TetrisGameState();
}

class _TetrisGameState extends State<TetrisGame> with TickerProviderStateMixin {
  static const int gridWidth = 10;
  static const int gridHeight = 20;
  List<List<bool>> grid = List.generate(gridHeight, (_) => List.filled(gridWidth, false));
  List<List<Color?>> gridColors = List.generate(gridHeight, (_) => List.filled(gridWidth, null));
  Timer? _timer;
  Tetromino? currentPiece;
  int currentPieceX = gridWidth ~/ 2 - 2;
  int currentPieceY = 0;
  int score = 0;
  int linesCleared = 0;
  Tetromino? nextPiece;
  Tetromino? heldPiece;
  bool canHold = true;
  AnimationController? _animationController;
  Animation<double>? _animation;
  bool _isPaused = false;
  bool _isSoftDropping = false;
  List<int> _clearingLines = [];

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: 300),
    );
    _animation = Tween(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _animationController!,
        curve: Curves.easeInOut,
      ),
    );
    _animationController!.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        setState(() {
          _clearingLines.clear();
        });
        _animationController!.reset();
      }
    });
    startGame();
  }

  void startGame() {
    grid = List.generate(gridHeight, (_) => List.filled(gridWidth, false));
    gridColors = List.generate(gridHeight, (_) => List.filled(gridWidth, null));
    score = 0;
    linesCleared = 0;
    heldPiece = null;
    canHold = true;
    _isSoftDropping = false;
    _spawnPiece();
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(Duration(milliseconds: _isSoftDropping ? 100 : 500), (timer) {
      setState(() {
        movePieceDown();
      });
    });
  }

  void _spawnPiece() {
    currentPiece = nextPiece ?? Tetromino.getShapes()[Random().nextInt(Tetromino.getShapes().length)];
    nextPiece = Tetromino.getShapes()[Random().nextInt(Tetromino.getShapes().length)];
    currentPieceX = gridWidth ~/ 2 - (currentPiece!.shape[0].length + 1) ~/ 2;
    currentPieceY = 0;
    if (checkCollision(currentPieceX, currentPieceY, currentPiece!)) {
      _timer?.cancel();
      showGameOverDialog();
    }
    canHold = true;
    _isSoftDropping = false;
  }

  void movePieceDown() {
    if (!checkCollision(currentPieceX, currentPieceY + 1, currentPiece!)) {
      currentPieceY++;
    } else {
      placePiece();
      clearLines();
      _spawnPiece();
    }
  }

  void movePieceLeft() {
    if (!checkCollision(currentPieceX - 1, currentPieceY, currentPiece!)) {
      setState(() {
        currentPieceX--;
      });
    }
  }

  void movePieceRight() {
    if (!checkCollision(currentPieceX + 1, currentPieceY, currentPiece!)) {
      setState(() {
        currentPieceX++;
      });
    }
  }

  void _rotatePiece() {
    if (currentPiece != null) {
      final rotatedPiece = Tetromino(
        currentPiece!.type,
        currentPiece!.color,
        currentPiece!.rotated(),
      );
      if (!checkCollision(currentPieceX, currentPieceY, rotatedPiece)) {
        setState(() {
          currentPiece = rotatedPiece;
        });
      }
    }
  }

  void _holdPiece() {
    if (canHold) {
      setState(() {
        if (heldPiece == null) {
          heldPiece = currentPiece;
          _spawnPiece();
        } else {
          Tetromino temp = currentPiece!;
          currentPiece = heldPiece;
          heldPiece = temp;
          currentPieceX = gridWidth ~/ 2 - (currentPiece!.shape[0].length + 1) ~/ 2;
          currentPieceY = 0;
          if (checkCollision(currentPieceX, currentPieceY, currentPiece!)) {
            _timer?.cancel();
            showGameOverDialog();
          }
        }
        canHold = false;
      });
    }
  }

  void softDropStart() {
    setState(() {
      _isSoftDropping = true;
      _startTimer();
    });
  }

  void softDropEnd() {
    setState(() {
      _isSoftDropping = false;
      _startTimer();
    });
  }

  void hardDrop() {
    if (currentPiece != null) {
      setState(() {
        while (!checkCollision(currentPieceX, currentPieceY + 1, currentPiece!)) {
          currentPieceY++;
        }
        placePiece();
        clearLines();
        _spawnPiece();
      });
    }
  }

  bool checkCollision(int x, int y, Tetromino piece) {
    for (int row = 0; row < piece.shape.length; row++) {
      for (int col = 0; col < piece.shape[row].length; col++) {
        if (piece.shape[row][col]) {
          final newX = x + col;
          final newY = y + row;
          if (newX < 0 || newX >= gridWidth || newY >= gridHeight || (newY >= 0 && grid[newY][newX])) {
            return true;
          }
        }
      }
    }
    return false;
  }

  void placePiece() {
    for (int row = 0; row < currentPiece!.shape.length; row++) {
      for (int col = 0; col < currentPiece!.shape[row].length; col++) {
        if (currentPiece!.shape[row][col]) {
          grid[currentPieceY + row][currentPieceX + col] = true;
          gridColors[currentPieceY + row][currentPieceX + col] = currentPiece!.color;
        }
      }
    }
  }

  void clearLines() {
    int linesClearedThisMove = 0;
    List<int> linesToClear = [];
    for (int row = gridHeight - 1; row >= 0; row--) {
      if (grid[row].every((cell) => cell)) {
        linesToClear.add(row);
        linesClearedThisMove++;
      }
    }
    
    if (linesClearedThisMove > 0) {
      linesCleared += linesClearedThisMove;
      score += _calculateScore(linesClearedThisMove);
      setState(() {
        _clearingLines = linesToClear;
      });
      _animationController?.forward();
      
      // Remove cleared lines
      for (int row in linesToClear.reversed) {
        grid.removeAt(row);
        gridColors.removeAt(row);
      }
      
      // Add new empty lines at the top
      for (int i = 0; i < linesClearedThisMove; i++) {
        grid.insert(0, List.filled(gridWidth, false));
        gridColors.insert(0, List.filled(gridWidth, null));
      }
    }
  }

  int _calculateScore(int lines) {
    switch (lines) {
      case 1:
        return 40;
      case 2:
        return 100;
      case 3:
        return 300;
      case 4:
        return 1200;
      default:
        return 0;
    }
  }

  void showGameOverDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Game Over'),
        content: Text('Your score: $score\nLines cleared: $linesCleared'),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              resetGame();
            },
            child: Text('Play Again'),
          ),
        ],
      ),
    );
  }

  void resetGame() {
    setState(() {
      startGame();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _animationController?.dispose();
    super.dispose();
  }

  int _getGhostY() {
    if (currentPiece == null) {
      return currentPieceY;
    }
    int ghostY = currentPieceY;
    while (!checkCollision(currentPieceX, ghostY + 1, currentPiece!)) {
      ghostY++;
    }
    return ghostY;
  }

  void _togglePause() {
    setState(() {
      _isPaused = !_isPaused;
      if (_isPaused) {
        _timer?.cancel();
        _showPauseDialog();
      } else {
        _startTimer();
      }
    });
  }

  void _showPauseDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: Text('Game Paused'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildInfoItem('Score', score.toString()),
            _buildInfoItem('Lines', linesCleared.toString()),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _togglePause();
            },
            child: Text('Resume'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              resetGame();
            },
            child: Text('New Game'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Flutter Tetris'),
        actions: [
          IconButton(
            icon: Icon(Icons.pause),
            onPressed: _togglePause,
          ),
        ],
      ),
      body: SafeArea(
        child: Stack(
          children: [
            _buildKeyboardListener(),
            Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildHoldPiece(),
                      _buildInfoDisplay(),
                      _buildNextPiece(),
                    ],
                  ),
                ),
                Expanded(
                  child: AspectRatio(
                    aspectRatio: gridWidth / gridHeight,
                    child: _buildGrid(),
                  ),
                ),
                _buildTouchControls(),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildKeyboardListener() {
    return Focus(
      autofocus: true,
      onKeyEvent: (FocusNode node, KeyEvent event) {
        if (event is KeyDownEvent) {
          // Left movement
          if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
            movePieceLeft();
            return KeyEventResult.handled;
          }
          
          // Right movement
          if (event.logicalKey == LogicalKeyboardKey.arrowRight) {
            movePieceRight();
            return KeyEventResult.handled;
          }
          
          // Rotation
          if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
            _rotatePiece();
            return KeyEventResult.handled;
          }
          
          // Soft drop start
          if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
            softDropStart();
            return KeyEventResult.handled;
          }
          
          // Hard drop
          if (event.logicalKey == LogicalKeyboardKey.space) {
            hardDrop();
            return KeyEventResult.handled;
          }
          
          // Hold piece
          if (event.logicalKey == LogicalKeyboardKey.keyC) {
            _holdPiece();
            return KeyEventResult.handled;
          }
          
          // Pause game with P or Escape
          if (event.logicalKey == LogicalKeyboardKey.keyP || event.logicalKey == LogicalKeyboardKey.escape) {
            _togglePause();
            return KeyEventResult.handled;
          }
        } else if (event is KeyUpEvent) {
          // End soft drop
          if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
            softDropEnd();
            return KeyEventResult.handled;
          }
        }
        return KeyEventResult.ignored;
      },
      child: Container(
        color: Colors.transparent,
        width: double.infinity,
        height: double.infinity,
      ),
    );
  }

  Widget _buildGrid() {
    const gridBackgroundColor = Color(0xFF121212);
    const gridLineColor = Color(0xFF4a4a4a);

    return Container(
      decoration: BoxDecoration(
        color: gridBackgroundColor,
        border: Border.all(color: gridLineColor, width: 0.5),
      ),
      child: GridView.builder(
        physics: NeverScrollableScrollPhysics(),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: gridWidth,
        ),
        itemCount: gridWidth * gridHeight,
        itemBuilder: (context, index) {
          final row = index ~/ gridWidth;
          final col = index % gridWidth;
          Color? cellColor = gridColors[row][col];
          
          if (currentPiece != null &&
              row >= currentPieceY &&
              row < currentPieceY + currentPiece!.shape.length &&
              col >= currentPieceX &&
              col < currentPieceX + currentPiece!.shape[0].length &&
              currentPiece!.shape[row - currentPieceY][col - currentPieceX]) {
            cellColor = currentPiece!.color;
          }
          
          // Ghost piece
          if (currentPiece != null) {
            int ghostY = _getGhostY();
            if (row >= ghostY &&
                row < ghostY + currentPiece!.shape.length &&
                col >= currentPieceX &&
                col < currentPieceX + currentPiece!.shape[0].length &&
                currentPiece!.shape[row - ghostY][col - currentPieceX] &&
                ghostY > currentPieceY) {
              cellColor = currentPiece!.color.withOpacity(0.3);
            }
          }
          
          // Line clear animation
          double opacity = 1.0;
          double scale = 1.0;
          if (_clearingLines.contains(row)) {
            opacity = 1 - _animation!.value;
            scale = 1 - (_animation!.value * 0.2);
          }
          
          return Transform.scale(
            scale: scale,
            child: Opacity(
              opacity: opacity,
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(3),
                  border: Border.all(color: gridLineColor, width: 0.5),
                  color: cellColor ?? Colors.transparent,
                  gradient: cellColor != null
                      ? LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            cellColor.withOpacity(0.7),
                            cellColor,
                          ],
                        )
                      : null,
                ),
                padding: const EdgeInsets.all(2),
              ),
            ),
          );
        },
      ),
    );
  }
  
  Widget _buildTouchControls() {
    return SizedBox(
      height: 80,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          Expanded(
            child: GestureDetector(
              onTap: movePieceLeft,
              child: Container(
                color: Colors.transparent,
                child: Center(
                  child: Icon(
                    Icons.arrow_back,
                    size: 40,
                    color: Colors.white.withOpacity(0.5),
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: GestureDetector(
              onTap: _rotatePiece,
              child: Container(
                color: Colors.transparent,
                child: Center(
                  child: Icon(
                    Icons.rotate_right,
                    size: 40,
                    color: Colors.white.withOpacity(0.5),
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: GestureDetector(
              onTap: hardDrop,
              child: Container(
                color: Colors.transparent,
                child: Center(
                  child: Icon(
                    Icons.arrow_downward,
                    size: 40,
                    color: Colors.white.withOpacity(0.5),
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: GestureDetector(
              onTap: movePieceRight,
              child: Container(
                color: Colors.transparent,
                child: Center(
                  child: Icon(
                    Icons.arrow_forward,
                    size: 40,
                    color: Colors.white.withOpacity(0.5),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNextPiece() {
    if (nextPiece == null) {
      return SizedBox.shrink();
    }
    return Column(
      children: [
        Text('Next', style: TextStyle(fontSize: 16)),
        SizedBox(height: 10),
        Container(
          width: 80,
          height: 60,
          decoration: BoxDecoration(
            border: Border.all(color: Colors.grey.shade600),
            color: Colors.black,
          ),
          child: GridView.builder(
            physics: NeverScrollableScrollPhysics(),
            shrinkWrap: true,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: nextPiece!.shape.isNotEmpty ? nextPiece!.shape[0].length : 1,
            ),
            itemCount: nextPiece!.shape.length * (nextPiece!.shape.isNotEmpty ? nextPiece!.shape[0].length : 1),
            itemBuilder: (context, index) {
              final row = index ~/ (nextPiece!.shape.isNotEmpty ? nextPiece!.shape[0].length : 1);
              final col = index % (nextPiece!.shape.isNotEmpty ? nextPiece!.shape[0].length : 1);
              if (row < nextPiece!.shape.length && col < nextPiece!.shape[row].length && nextPiece!.shape[row][col]) {
                return Container(
                  decoration: BoxDecoration(
                    color: nextPiece!.color,
                    borderRadius: BorderRadius.circular(3),
                    border: Border.all(color: Colors.grey.shade800, width: 0.5),
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        nextPiece!.color.withOpacity(0.7),
                        nextPiece!.color,
                      ],
                    ),
                  ),
                );
              } else {
                return Container();
              }
            },
          ),
        ),
      ],
    );
  }

  Widget _buildHoldPiece() {
    return GestureDetector(
      onTap: _holdPiece,
      child: Column(
        children: [
          Text('Hold', style: TextStyle(fontSize: 16)),
          SizedBox(height: 10),
          Container(
            width: 80,
            height: 60,
            decoration: BoxDecoration(
              border: Border.all(color: Colors.grey.shade600),
              color: Colors.black,
            ),
            child: heldPiece == null
                ? Center(child: Text('Empty', style: TextStyle(color: Colors.grey)))
                : GridView.builder(
                    physics: NeverScrollableScrollPhysics(),
                    shrinkWrap: true,
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: heldPiece!.shape.isNotEmpty ? heldPiece!.shape[0].length : 1,
                    ),
                    itemCount: heldPiece!.shape.length * (heldPiece!.shape.isNotEmpty ? heldPiece!.shape[0].length : 1),
                    itemBuilder: (context, index) {
                      final row = index ~/ (heldPiece!.shape.isNotEmpty ? heldPiece!.shape[0].length : 1);
                      final col = index % (heldPiece!.shape.isNotEmpty ? heldPiece!.shape[0].length : 1);
                      if (row < heldPiece!.shape.length && col < heldPiece!.shape[row].length && heldPiece!.shape[row][col]) {
                        return Container(
                          decoration: BoxDecoration(
                            color: heldPiece!.color,
                            borderRadius: BorderRadius.circular(3),
                            border: Border.all(color: Colors.grey.shade800, width: 0.5),
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                heldPiece!.color.withOpacity(0.7),
                                heldPiece!.color,
                              ],
                            ),
                          ),
                        );
                      } else {
                        return Container();
                      }
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoDisplay() {
    return Container(
      padding: EdgeInsets.all(16),
      margin: EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.black,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.grey.shade600),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildInfoItem('Score', score.toString()),
          _buildInfoItem('Lines', linesCleared.toString()),
        ],
      ),
    );
  }

  Widget _buildInfoItem(String title, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: TextStyle(fontSize: 18, color: Colors.grey.shade300),
          ),
          Text(
            value,
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
          ),
        ],
      ),
    );
  }
}