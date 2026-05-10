# InkFlow — Production-Grade Note-Taking App

## 1. Project Overview

**InkFlow** is a tablet-first, offline-first, subscription-free note-taking application engineered for low-latency handwriting, infinite canvas, and unlimited notebooks. Built with Flutter targeting Android tablets (primary), iPadOS, Windows, and Web.

> [!IMPORTANT]
> This plan covers the **complete system architecture** followed by **Phase 1 MVP implementation**, starting with the most critical subsystem: the **Low-Latency Vector Stroke Rendering Engine**.

---

## 2. Open Questions

> [!IMPORTANT]
> **App Name**: I'm using "InkFlow" as a working name. Do you have a preferred name?

> [!IMPORTANT]
> **Flutter SDK**: Do you already have Flutter installed? Which version? I'll target Flutter 3.24+ with Impeller rendering.

> [!IMPORTANT]
> **Organization ID**: What reverse-domain org name should I use? (e.g., `com.ravikumawat.inkflow`)

> [!IMPORTANT]
> **Target Platforms for MVP**: Should the MVP target only Android tablets, or also include web for faster iteration/testing?

---

## 3. System Architecture

### 3.1 High-Level Architecture Diagram

```mermaid
graph TB
    subgraph "Presentation Layer"
        UI[Widget Tree / Screens]
        CP[CustomPainter Rendering]
        IV[InteractiveViewer / Viewport]
    end

    subgraph "State Management (Riverpod)"
        NP[Notebook Providers]
        EP[Editor Providers]
        SP[Stroke Providers]
        TP[Tool Providers]
    end

    subgraph "Domain Layer"
        UC[Use Cases]
        ENT[Entities: Notebook, Page, Stroke]
        RI[Repository Interfaces]
    end

    subgraph "Rendering Engine"
        SE[Stroke Engine]
        QT[QuadTree Spatial Index]
        SC[Stroke Cache / PictureRecorder]
        VP[Viewport Culler]
        SM[Stroke Smoother / Bezier]
    end

    subgraph "Data Layer"
        LR[Local Repository]
        CR[Cloud Repository]
        DB[(Drift/SQLite)]
        HV[(Hive - Cache)]
        FS[File Storage]
    end

    subgraph "Sync Engine"
        SQ[Sync Queue]
        CM[Conflict Manager]
        BG[Background Isolate]
    end

    UI --> NP & EP & TP
    EP --> SP
    CP --> SE
    SE --> QT & SC & SM
    VP --> QT
    SP --> UC
    UC --> RI
    RI --> LR & CR
    LR --> DB & HV & FS
    CR --> SQ
    SQ --> CM --> BG
```

### 3.2 Rendering Pipeline

```mermaid
graph LR
    A[Pointer Event] --> B[Input Filter<br/>Palm Rejection]
    B --> C[Point Processor<br/>Pressure/Tilt]
    C --> D[Stroke Smoother<br/>Catmull-Rom]
    D --> E[Active Stroke<br/>Buffer]
    E --> F[CustomPainter]
    F --> G[Viewport Culler<br/>QuadTree Query]
    G --> H[Cached Layer<br/>PictureRecorder]
    H --> I[Composite<br/>Active + Cached]
    I --> J[GPU / Impeller]
```

**Key Optimization Strategy:**
- **Two-layer rendering**: Completed strokes → cached `Picture` (redrawn only on zoom/pan). Active stroke → painted every frame on a separate layer.
- **Viewport culling**: QuadTree queries return only visible strokes. O(log N) lookup.
- **Incremental caching**: New completed strokes are appended to the cached picture, not re-rendered from scratch.

### 3.3 Data Flow

```mermaid
sequenceDiagram
    participant User
    participant Listener as Listener Widget
    participant Controller as EditorController
    participant Engine as StrokeEngine
    participant QuadTree
    participant Painter as CustomPainter
    participant Storage as LocalStorage

    User->>Listener: Stylus Down
    Listener->>Controller: onPointerDown (filtered)
    Controller->>Engine: beginStroke(point, pressure, tilt)
    Engine->>Painter: notify active stroke update

    User->>Listener: Stylus Move (continuous)
    Listener->>Controller: onPointerMove
    Controller->>Engine: addPoint(point, pressure)
    Engine-->>Engine: Catmull-Rom smoothing
    Engine->>Painter: notify (repaint active layer only)

    User->>Listener: Stylus Up
    Listener->>Controller: onPointerUp
    Controller->>Engine: endStroke()
    Engine->>QuadTree: insert(completedStroke)
    Engine->>Painter: rebuild cache, clear active
    Engine->>Storage: persistStroke(async)
```

---

## 4. Folder Structure

```
lib/
├── main.dart                          # App entry, ProviderScope, MaterialApp
├── app/
│   ├── app.dart                       # Root app widget
│   ├── router.dart                    # GoRouter navigation
│   └── theme/
│       ├── app_theme.dart             # Light/dark themes
│       ├── colors.dart                # Color palette
│       └── typography.dart            # Text styles
│
├── core/
│   ├── constants/                     # App-wide constants
│   ├── extensions/                    # Dart extensions
│   ├── errors/                        # Failure classes
│   ├── utils/                         # Utilities (debounce, throttle, etc.)
│   └── di/                            # Dependency injection providers
│
├── rendering/                         # ★ RENDERING ENGINE (Module 1)
│   ├── engine/
│   │   ├── stroke_engine.dart         # Core stroke lifecycle manager
│   │   ├── stroke_smoother.dart       # Catmull-Rom / Bezier interpolation
│   │   ├── point_processor.dart       # Pressure/tilt normalization
│   │   └── input_filter.dart          # Palm rejection, device filtering
│   ├── spatial/
│   │   ├── quad_tree.dart             # QuadTree spatial index
│   │   └── viewport_culler.dart       # Visible-stroke query engine
│   ├── cache/
│   │   ├── stroke_cache.dart          # PictureRecorder cache manager
│   │   └── tile_manager.dart          # Tile-based caching (future)
│   ├── painters/
│   │   ├── canvas_painter.dart        # Main CustomPainter
│   │   ├── active_stroke_painter.dart # Live stroke overlay painter
│   │   └── background_painter.dart    # Grid/ruled/dot backgrounds
│   └── models/
│       ├── stroke.dart                # Stroke data model
│       ├── stroke_point.dart          # Individual point with metadata
│       ├── stroke_style.dart          # Pen style (color, width, tool)
│       └── canvas_viewport.dart       # Viewport transform state
│
├── editor/                            # ★ EDITOR FEATURE
│   ├── domain/
│   │   ├── entities/
│   │   └── usecases/
│   ├── data/
│   │   └── repositories/
│   └── presentation/
│       ├── screens/
│       │   └── editor_screen.dart     # Main drawing screen
│       ├── widgets/
│       │   ├── canvas_area.dart       # InteractiveViewer + painters
│       │   ├── toolbar.dart           # Tool selection bar
│       │   └── page_navigator.dart    # Page thumbnails
│       └── providers/
│           ├── editor_provider.dart   # Editor state (Riverpod)
│           ├── tool_provider.dart     # Active tool state
│           └── history_provider.dart  # Undo/redo stack
│
├── notebook/                          # ★ NOTEBOOK MANAGEMENT
│   ├── domain/
│   │   ├── entities/
│   │   │   ├── notebook.dart
│   │   │   └── page.dart
│   │   └── usecases/
│   ├── data/
│   │   ├── repositories/
│   │   └── datasources/
│   └── presentation/
│       ├── screens/
│       │   ├── home_screen.dart       # Notebook grid/list
│       │   └── notebook_detail.dart   # Page list within notebook
│       ├── widgets/
│       └── providers/
│
├── storage/                           # ★ LOCAL STORAGE
│   ├── database/
│   │   ├── app_database.dart          # Drift database definition
│   │   ├── daos/                      # Data access objects
│   │   └── tables/                    # Table definitions
│   ├── file_storage/
│   │   └── stroke_file_manager.dart   # Binary stroke serialization
│   └── preferences/
│       └── app_preferences.dart       # Hive user preferences
│
├── sync/                              # ★ SYNC ENGINE (Phase 2)
│   ├── sync_engine.dart
│   ├── sync_queue.dart
│   └── conflict_resolver.dart
│
├── auth/                              # ★ AUTH (Phase 2)
│
├── ai/                                # ★ AI FEATURES (Phase 3)
│
└── shared/
    ├── widgets/                        # Shared UI components
    └── models/                         # Shared data models
```

---

## 5. Core Data Models

### 5.1 Stroke Model

```dart
class StrokePoint {
  final double x;
  final double y;
  final double pressure;    // 0.0 – 1.0
  final double tilt;         // radians
  final int timestamp;       // microseconds

  const StrokePoint({
    required this.x, required this.y,
    this.pressure = 1.0, this.tilt = 0.0,
    required this.timestamp,
  });
}

enum StrokeTool { pen, highlighter, eraser, marker, calligraphy }

class StrokeStyle {
  final StrokeTool tool;
  final Color color;
  final double width;
  final double opacity;
  final bool pressureSensitive;

  const StrokeStyle({...});
}

class Stroke {
  final String id;
  final StrokeStyle style;
  final List<StrokePoint> rawPoints;
  final List<Offset> smoothedPath;   // Pre-computed Bezier output
  final Rect boundingBox;            // For spatial indexing
  final int createdAt;
  final int pageId;

  const Stroke({...});
}
```

### 5.2 Notebook/Page Model

```dart
class Notebook {
  final String id;
  final String title;
  final String? coverColor;
  final DateTime createdAt;
  final DateTime updatedAt;
  final int pageCount;
  final NotebookTemplate template;
}

class NotePage {
  final String id;
  final String notebookId;
  final int pageNumber;
  final PageBackground background; // blank, ruled, grid, dot
  final double width;   // logical pixels (infinite canvas uses viewport)
  final double height;
  final List<String> strokeIds;    // References, loaded lazily
}
```

---

## 6. Technology Decisions

| Component | Choice | Rationale |
|-----------|--------|-----------|
| **Rendering** | Impeller + CustomPainter | AOT shaders, tile-based GPU, no jank |
| **State Mgmt** | Riverpod (code-gen) | Type-safe, testable, tree-shakeable |
| **Local DB** | Drift (SQLite) | Relational integrity, migrations, complex queries |
| **Cache/Prefs** | Hive | Fast key-value for preferences and ephemeral data |
| **Stroke Storage** | Binary files + SQLite metadata | Strokes stored as binary blobs for speed; metadata in Drift for querying |
| **Spatial Index** | Custom QuadTree | O(log N) viewport queries, essential for large notebooks |
| **Stroke Smoothing** | Catmull-Rom splines | Passes through control points exactly, natural feel |
| **Input Handling** | `Listener` widget | Raw pointer events for lowest latency (not GestureDetector) |
| **Navigation** | GoRouter | Declarative, deep-linking support |
| **Serialization** | Freezed + json_serializable | Immutable models with code generation |

---

## 7. Performance Optimization Strategy

### 7.1 Rendering Performance

| Technique | Impact | Implementation |
|-----------|--------|----------------|
| **Two-layer painting** | Eliminates full redraws during drawing | Active stroke on overlay; completed strokes cached |
| **PictureRecorder cache** | Completed strokes drawn once, replayed as image | Invalidated only on zoom/pan/edit |
| **QuadTree culling** | Only visible strokes rendered | Spatial query with viewport rect |
| **RepaintBoundary isolation** | Canvas repaints don't trigger widget tree rebuild | Wrap CustomPaint in RepaintBoundary |
| **Path batching** | Single drawPath per stroke, not per-segment | Build Path from smoothed points |
| **Lazy page loading** | Only active page strokes in memory | Load/unload on page navigation |
| **Stroke simplification** | Reduce point count on zoom-out | Douglas-Peucker for LOD |

### 7.2 Memory Management

- **Stroke pagination**: Load strokes per viewport tile, evict off-screen tiles
- **Binary serialization**: Custom compact format (not JSON) for stroke data
- **Isolate offloading**: Heavy operations (smoothing large strokes, export) run on background isolates
- **Weak references**: Cached pictures use weak refs, GC-friendly

### 7.3 Input Latency Targets

| Metric | Target | Strategy |
|--------|--------|----------|
| Touch-to-pixel | < 16ms (1 frame at 60Hz) | Direct Listener, no gesture arena delay |
| Stroke smoothing | < 2ms per point | Incremental Catmull-Rom, no full recalc |
| Undo/redo | < 8ms | Stack-based, no re-render of entire canvas |

---

## 8. Storage Architecture

```mermaid
graph TB
    subgraph "Hot Storage (In-Memory)"
        AS[Active Strokes]
        SC[Stroke Cache - Pictures]
        QT[QuadTree Index]
    end

    subgraph "Warm Storage (Drift/SQLite)"
        NB[notebooks table]
        PG[pages table]
        SM[stroke_metadata table]
    end

    subgraph "Cold Storage (File System)"
        SF[Stroke binary files<br/>per-page chunks]
        TH[Page thumbnails]
        EX[Exported PDFs]
    end

    AS -->|endStroke| SM
    AS -->|serialize| SF
    SC -->|rebuild from| SF
    QT -->|rebuild from| SM
```

**Stroke Binary Format** (custom, compact):
```
[Header: 4 bytes version][StrokeCount: 4 bytes]
Per stroke:
  [ID: 16 bytes UUID][Tool: 1 byte][Color: 4 bytes ARGB][Width: 4 bytes float]
  [PointCount: 4 bytes]
  Per point:
    [X: 4 bytes float][Y: 4 bytes float][Pressure: 2 bytes][Tilt: 2 bytes][Time: 4 bytes]
```

This gives ~16 bytes per point vs ~80+ bytes in JSON — **5x storage reduction**.

---

## 9. Sync Architecture (Phase 2 — Design Only)

```mermaid
graph LR
    A[Local Change] --> B[Change Log<br/>append-only]
    B --> C[Sync Queue<br/>background isolate]
    C --> D{Online?}
    D -->|Yes| E[Push to Cloud]
    D -->|No| F[Queue persisted<br/>retry later]
    E --> G[Server Merge]
    G --> H[Pull Updates]
    H --> I[Local Apply]
```

- **Operation-based sync**: Track insert/update/delete operations, not full snapshots
- **Conflict resolution**: Last-writer-wins for metadata; stroke-level merge for content (strokes are append-only, conflicts rare)
- **Eventually consistent**: No real-time collaboration in Phase 2

---

## 10. Proposed Implementation — Phase 1 MVP

### Module Execution Order

```mermaid
graph LR
    M1[Module 1<br/>Stroke Engine] --> M2[Module 2<br/>Editor Screen]
    M2 --> M3[Module 3<br/>Tools & Toolbar]
    M3 --> M4[Module 4<br/>Undo/Redo]
    M4 --> M5[Module 5<br/>Notebook Mgmt]
    M5 --> M6[Module 6<br/>Storage Layer]
    M6 --> M7[Module 7<br/>Page System]
    M7 --> M8[Module 8<br/>Export PDF]
    M8 --> M9[Module 9<br/>Theming & Polish]
```

### First Implementation: Module 1 — Low-Latency Stroke Rendering Engine

This is the **most critical subsystem** and will be implemented first. It includes:

#### [NEW] `lib/rendering/models/stroke_point.dart`
- Immutable point with x, y, pressure, tilt, timestamp
- Factory constructors from PointerEvent

#### [NEW] `lib/rendering/models/stroke_style.dart`
- Tool type enum, color, width, opacity, pressure sensitivity flag

#### [NEW] `lib/rendering/models/stroke.dart`
- Stroke entity with ID, style, points, bounding box
- Methods: `addPoint()`, `finalize()`, `toPath()`

#### [NEW] `lib/rendering/models/canvas_viewport.dart`
- Viewport transform state (offset, scale)
- Methods: `worldToScreen()`, `screenToWorld()`, `visibleRect()`

#### [NEW] `lib/rendering/engine/stroke_smoother.dart`
- Catmull-Rom spline interpolation
- Incremental smoothing (append-only, no full recalculation)
- Configurable tension parameter

#### [NEW] `lib/rendering/engine/point_processor.dart`
- Normalize pressure (0.0–1.0)
- Calculate dynamic stroke width from pressure
- Tilt-based width modulation

#### [NEW] `lib/rendering/engine/input_filter.dart`
- Palm rejection: filter by `PointerDeviceKind` and `radiusMajor`
- Stylus-priority mode: ignore touch when stylus is active
- Minimum distance filter (avoid redundant points)

#### [NEW] `lib/rendering/engine/stroke_engine.dart`
- Core engine managing active stroke + completed strokes
- Methods: `beginStroke()`, `updateStroke()`, `endStroke()`
- Maintains QuadTree, manages cache invalidation
- Extends `ChangeNotifier` for painter subscription

#### [NEW] `lib/rendering/spatial/quad_tree.dart`
- Generic QuadTree with configurable max depth and max items per node
- Insert, remove, query by rect
- Rebuild on bulk operations

#### [NEW] `lib/rendering/spatial/viewport_culler.dart`
- Queries QuadTree with current viewport rect
- Returns sorted stroke list for correct z-order rendering

#### [NEW] `lib/rendering/cache/stroke_cache.dart`
- Uses `PictureRecorder` to cache completed strokes as `Picture`
- Invalidation strategies: dirty flag, zoom-level change, edit operation
- Memory-aware: limits cache size

#### [NEW] `lib/rendering/painters/canvas_painter.dart`
- Main `CustomPainter`: renders cached picture + active stroke
- Efficient `shouldRepaint` using dirty flags
- Viewport transform application

#### [NEW] `lib/rendering/painters/active_stroke_painter.dart`
- Lightweight painter for the live stroke only
- Repaints every frame during drawing
- Uses `Listenable` repaint trigger

#### [NEW] `lib/rendering/painters/background_painter.dart`
- Renders page backgrounds: blank, ruled, grid, dotted
- Cached separately, only invalidates on zoom

#### [NEW] `lib/editor/presentation/screens/editor_screen.dart`
- Minimal editor screen wiring up the rendering engine
- `Listener` widget for raw pointer events
- `InteractiveViewer` for zoom/pan
- `Stack` with RepaintBoundary-wrapped painters

#### [NEW] `lib/editor/presentation/widgets/canvas_area.dart`
- Composites background + cached + active stroke layers
- Manages gesture mode switching (draw vs. navigate)

#### [NEW] `lib/editor/presentation/providers/editor_provider.dart`
- Riverpod provider wrapping StrokeEngine
- Exposes drawing state to UI

#### [NEW] `lib/editor/presentation/providers/tool_provider.dart`
- Active tool selection (pen, highlighter, eraser)
- Current stroke style

#### [NEW] `lib/editor/presentation/widgets/toolbar.dart`
- Minimal floating toolbar for MVP: pen, highlighter, eraser, undo, redo
- Color picker, width slider

#### [MODIFY] `lib/main.dart`
- App entry point with ProviderScope and MaterialApp
- Routes to editor screen for MVP

#### [NEW] `lib/app/theme/app_theme.dart`
- Dark and light theme definitions
- Premium color palette

---

## 11. Verification Plan

### Automated Tests

```bash
# Unit tests for core engine
flutter test test/rendering/

# Widget tests for editor screen
flutter test test/editor/

# Integration test on device
flutter test integration_test/
```

**Unit tests to write:**
- StrokeSmoother: verify Catmull-Rom output matches expected curves
- QuadTree: insert/query/remove correctness, boundary conditions
- StrokeEngine: lifecycle (begin → update → end), undo/redo integrity
- InputFilter: palm rejection filtering, stylus priority
- ViewportCuller: correct stroke subset for viewport rect

### Manual Verification
- Run on Android tablet emulator (and physical device if available)
- Verify: draw strokes, zoom/pan, background rendering
- Profile with Flutter DevTools: target < 8ms per frame at 120Hz
- Verify palm rejection behavior
- Stress test: 1000+ strokes, confirm no frame drops during pan/zoom

### Performance Benchmarks
- Measure touch-to-pixel latency with DevTools timeline
- Measure frame times during continuous drawing
- Measure frame times during pan/zoom with 500+ strokes
- Memory profiling: ensure no leaks during page navigation
