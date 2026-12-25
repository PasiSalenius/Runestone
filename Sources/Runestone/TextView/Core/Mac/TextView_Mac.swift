// swiftlint:disable file_length
#if os(macOS)
import AppKit
import UniformTypeIdentifiers

// swiftlint:disable:next type_body_length
/// A type similiar to NSTextView with features commonly found in code editors.
///
/// `TextView` is a performant implementation of a text view with features such as showing line numbers, searching for text and replacing results, syntax highlighting, showing invisible characters and more.
///
/// The type does not subclass `NSTextView` but its interface is kept close to `NSTextView`.
///
/// When initially configuring the `TextView` with a theme, a language and the text to be shown, it is recommended to use the ``setState(_:addUndoAction:)`` function.
/// The function takes an instance of ``TextViewState`` as input which can be created on a background queue to avoid blocking the main queue while doing the initial parse of a text.
open class TextView: NSView, NSMenuItemValidation {
    /// Describes a custom item to be added to the context menu.
    public struct MenuItem {
        /// The title of the menu item.
        public let title: String
        /// An optional image displayed next to the title.
        public let image: NSImage?
        /// An optional keyboard shortcut for menu item.
        public let keyEquivalent: String
        /// The closure to invoke when the menu item is selected. Receives the currently selected text.
        public let action: (String) -> Void

        public init(title: String, image: NSImage? = nil, keyEquivalent: String = "", action: @escaping (String) -> Void) {
            self.title = title
            self.image = image
            self.keyEquivalent = keyEquivalent
            self.action = action
        }
    }

    /// Delegate to receive callbacks for events triggered by the editor.
    public weak var editorDelegate: TextViewDelegate?
    /// Custom menu items appended to the end of the context menu.
    public var customMenuItems: [MenuItem] = [] {
        didSet { setupMenu() }
    }
    /// Returns a Boolean value indicating whether this object can become the first responder.
    override public var acceptsFirstResponder: Bool {
        true
    }
    /// A Boolean value indicating whether the view uses a flipped coordinate system.
    override public var isFlipped: Bool {
        true
    }
    /// A Boolean value that indicates whether the text view is editable.
    public var isEditable: Bool {
        get {
            textViewController.isEditable
        }
        set {
            if newValue != isEditable {
                textViewController.isEditable = newValue

                if FindController.shared.textView === self {
                    FindController.shared.updateReplaceButtonState()
                }
            }
        }
    }
    /// Whether the text view is in a state where the contents can be edited.
    public var isEditing: Bool {
        get {
            textViewController.isEditing
        }
        set {
            if newValue != isEditing {
                textViewController.isEditing = newValue
                updateCaretVisibility()
            }
        }
    }
    /// The text that the text view displays.
    public var text: String {
        get {
            textViewController.text
        }
        set {
            textViewController.text = newValue
        }
    }
    /// Colors and fonts to be used by the editor.
    public var theme: Theme {
        get {
            textViewController.theme
        }
        set {
            textViewController.theme = newValue
        }
    }
    /// Character pairs are used by the editor to automatically insert a trailing character when the user types the leading character.
    ///
    /// Common usages of this includes the \" character to surround strings and { } to surround a scope.
    public var characterPairs: [CharacterPair] {
        get {
            textViewController.characterPairs
        }
        set {
            textViewController.characterPairs = newValue
        }
    }
    /// Determines what should happen to the trailing component of a character pair when deleting the leading component. Defaults to `disabled` meaning that nothing will happen.
    public var characterPairTrailingComponentDeletionMode: CharacterPairTrailingComponentDeletionMode {
        get {
            textViewController.characterPairTrailingComponentDeletionMode
        }
        set {
            textViewController.characterPairTrailingComponentDeletionMode = newValue
        }
    }
    /// Characters that double-click word selection should extend across.
    ///
    /// By default, double-clicking selects a single alphanumeric word. Setting this property allows word selection to extend
    /// across the specified connector characters. For example, setting this to `CharacterSet(charactersIn: "-")` causes
    /// double-clicking any part of a UUID like `550e8400-e29b-41d4` to select the entire string including dashes.
    public var wordSelectionConnectorCharacters: CharacterSet {
        get {
            textViewController.wordSelectionConnectorCharacters
        }
        set {
            textViewController.wordSelectionConnectorCharacters = newValue
        }
    }
    /// Enable to show line numbers in the gutter.
    public var showLineNumbers: Bool {
        get {
            textViewController.showLineNumbers
        }
        set {
            textViewController.showLineNumbers = newValue
        }
    }
    /// Enable to show highlight the selected lines. The selection is only shown in the gutter when multiple lines are selected.
    public var lineSelectionDisplayType: LineSelectionDisplayType {
        get {
            textViewController.lineSelectionDisplayType
        }
        set {
            textViewController.lineSelectionDisplayType = newValue
        }
    }
    /// The text view renders invisible tabs when enabled. The `tabsSymbol` is used to render tabs.
    public var showTabs: Bool {
        get {
            textViewController.showTabs
        }
        set {
            textViewController.showTabs = newValue
        }
    }
    /// The text view renders invisible spaces when enabled.
    ///
    /// The `spaceSymbol` is used to render spaces.
    public var showSpaces: Bool {
        get {
            textViewController.showSpaces
        }
        set {
            textViewController.showSpaces = newValue
        }
    }
    /// The text view renders invisible spaces when enabled.
    ///
    /// The `nonBreakingSpaceSymbol` is used to render spaces.
    public var showNonBreakingSpaces: Bool {
        get {
            textViewController.showNonBreakingSpaces
        }
        set {
            textViewController.showNonBreakingSpaces = newValue
        }
    }
    /// The text view renders invisible line breaks when enabled.
    ///
    /// The `lineBreakSymbol` is used to render line breaks.
    public var showLineBreaks: Bool {
        get {
            textViewController.showLineBreaks
        }
        set {
            textViewController.showLineBreaks = newValue
        }
    }
    /// The text view renders invisible soft line breaks when enabled.
    ///
    /// The `softLineBreakSymbol` is used to render line breaks. These line breaks are typically represented by the U+2028 unicode character. Runestone does not provide any key commands for inserting these but supports rendering them.
    public var showSoftLineBreaks: Bool {
        get {
            textViewController.showSoftLineBreaks
        }
        set {
            textViewController.showSoftLineBreaks = newValue
        }
    }
    /// Symbol used to display tabs.
    ///
    /// The value is only used when invisible tab characters is enabled. The default is ▸.
    ///
    /// Common characters for this symbol include ▸, ⇥, ➜, ➞, and ❯.
    public var tabSymbol: String {
        get {
            textViewController.tabSymbol
        }
        set {
            textViewController.tabSymbol = newValue
        }
    }
    /// Symbol used to display spaces.
    ///
    /// The value is only used when showing invisible space characters is enabled. The default is ·.
    ///
    /// Common characters for this symbol include ·, •, and _.
    public var spaceSymbol: String {
        get {
            textViewController.spaceSymbol
        }
        set {
            textViewController.spaceSymbol = newValue
        }
    }
    /// Symbol used to display non-breaking spaces.
    ///
    /// The value is only used when showing invisible space characters is enabled. The default is ·.
    ///
    /// Common characters for this symbol include ·, •, and _.
    public var nonBreakingSpaceSymbol: String {
        get {
            textViewController.nonBreakingSpaceSymbol
        }
        set {
            textViewController.nonBreakingSpaceSymbol = newValue
        }
    }
    /// Symbol used to display line break.
    ///
    /// The value is only used when showing invisible line break characters is enabled. The default is ¬.
    ///
    /// Common characters for this symbol include ¬, ↵, ↲, ⤶, and ¶.
    public var lineBreakSymbol: String {
        get {
            textViewController.lineBreakSymbol
        }
        set {
            textViewController.lineBreakSymbol = newValue
        }
    }
    /// Symbol used to display soft line breaks.
    ///
    /// The value is only used when showing invisible soft line break characters is enabled. The default is ¬.
    ///
    /// Common characters for this symbol include ¬, ↵, ↲, ⤶, and ¶.
    public var softLineBreakSymbol: String {
        get {
            textViewController.softLineBreakSymbol
        }
        set {
            textViewController.softLineBreakSymbol = newValue
        }
    }
    /// The strategy used when indenting text.
    public var indentStrategy: IndentStrategy {
        get {
            textViewController.indentStrategy
        }
        set {
            textViewController.indentStrategy = newValue
        }
    }
    /// The amount of padding before the line numbers inside the gutter.
    public var gutterLeadingPadding: CGFloat {
        get {
            textViewController.gutterLeadingPadding
        }
        set {
            textViewController.gutterLeadingPadding = newValue
        }
    }
    /// The amount of padding after the line numbers inside the gutter.
    public var gutterTrailingPadding: CGFloat {
        get {
            textViewController.gutterTrailingPadding
        }
        set {
            textViewController.gutterTrailingPadding = newValue
        }
    }
    /// The minimum amount of characters to use for width calculation inside the gutter.
    public var gutterMinimumCharacterCount: Int {
        get {
            textViewController.gutterMinimumCharacterCount
        }
        set {
            textViewController.gutterMinimumCharacterCount = newValue
        }
    }
    /// The amount of spacing surrounding the lines.
    public var textContainerInset: NSEdgeInsets {
        get {
            textViewController.textContainerInset
        }
        set {
            textViewController.textContainerInset = newValue
        }
    }
    /// When line wrapping is disabled, users can scroll the text view horizontally to see the entire line.
    ///
    /// Line wrapping is enabled by default.
    public var isLineWrappingEnabled: Bool {
        get {
            textViewController.isLineWrappingEnabled
        }
        set {
            textViewController.isLineWrappingEnabled = newValue
        }
    }
    /// Line break mode for text view. The default value is .byWordWrapping meaning that wrapping occurs on word boundaries.
    public var lineBreakMode: LineBreakMode {
        get {
            textViewController.lineBreakMode
        }
        set {
            textViewController.lineBreakMode = newValue
        }
    }
    /// Width of the gutter.
    public var gutterWidth: CGFloat {
        textViewController.gutterWidth
    }
    /// The line-height is multiplied with the value.
    public var lineHeightMultiplier: CGFloat {
        get {
            textViewController.lineHeightMultiplier
        }
        set {
            textViewController.lineHeightMultiplier = newValue
        }
    }
    /// The number of points by which to adjust kern. The default value is 0 meaning that kerning is disabled.
    public var kern: CGFloat {
        get {
            textViewController.kern
        }
        set {
            textViewController.kern = newValue
        }
    }
    /// The text view shows a page guide when enabled. Use `pageGuideColumn` to specify the location of the page guide.
    public var showPageGuide: Bool {
        get {
            textViewController.showPageGuide
        }
        set {
            textViewController.showPageGuide = newValue
        }
    }
    /// Specifies the location of the page guide. Use `showPageGuide` to specify if the page guide should be shown.
    public var pageGuideColumn: Int {
        get {
            textViewController.pageGuideColumn
        }
        set {
            textViewController.pageGuideColumn = newValue
        }
    }
    /// Automatically scrolls the text view to show the caret when typing or moving the caret.
    public var isAutomaticScrollEnabled: Bool {
        get {
            textViewController.isAutomaticScrollEnabled
        }
        set {
            textViewController.isAutomaticScrollEnabled = newValue
        }
    }
    /// Height of the text view's content, excluding any overscroll.
    ///
    /// Use this to size the text view to fit its content, for example when hosting it in an enclosing scroll view.
    public var contentHeight: CGFloat {
        textViewController.contentSizeService.contentHeight
    }
    /// Amount of overscroll to add in the vertical direction.
    ///
    /// The overscroll is a factor of the scrollable area height and will not take into account any insets. 0 means no overscroll and 1 means an amount equal to the height of the text view. Detaults to 0.
    public var verticalOverscrollFactor: CGFloat {
        get {
            textViewController.verticalOverscrollFactor
        }
        set {
            textViewController.verticalOverscrollFactor = newValue
        }
    }
    /// Amount of overscroll to add in the horizontal direction.
    ///
    /// The overscroll is a factor of the scrollable area height and will not take into account any insets or the width of the gutter. 0 means no overscroll and 1 means an amount equal to the width of the text view. Detaults to 0.
    public var horizontalOverscrollFactor: CGFloat {
        get {
            textViewController.horizontalOverscrollFactor
        }
        set {
            textViewController.horizontalOverscrollFactor = newValue
        }
    }
    /// Ranges in the text to be highlighted. The color defined by the background will be drawen behind the text.
    public var highlightedRanges: [HighlightedRange] {
        get {
            textViewController.highlightedRanges
        }
        set {
            textViewController.highlightedRanges = newValue
        }
    }
    /// Wheter the text view should loop when navigating through highlighted ranges using `selectPreviousHighlightedRange` or `selectNextHighlightedRange` on the text view.
    public var highlightedRangeLoopingMode: HighlightedRangeLoopingMode {
        get {
            textViewController.highlightedRangeLoopingMode
        }
        set {
            textViewController.highlightedRangeLoopingMode = newValue
        }
    }
    /// Line endings to use when inserting a line break.
    ///
    /// The value only affects new line breaks inserted in the text view and changing this value does not change the line endings of the text in the text view. Defaults to Unix (LF).
    ///
    /// The TextView will only update the line endings when text is modified through an external event, such as when the user typing on the keyboard, when the user is replacing selected text, and when pasting text into the text view. In all other cases, you should make sure that the text provided to the text view uses the desired line endings. This includes when calling ``TextView/setState(_:addUndoAction:)``.
    public var lineEndings: LineEnding {
        get {
            textViewController.lineEndings
        }
        set {
            textViewController.lineEndings = newValue
        }
    }
    /// The color of the insertion point. This can be used to control the color of the caret.
    public var insertionPointColor: NSColor = .label {
        didSet {
            if insertionPointColor != oldValue {
                caretView.color = insertionPointColor
            }
        }
    }
    /// The color of the selection highlight.
    public var selectionHighlightColor: NSColor = .selectedTextBackgroundColor {
        didSet {
            if selectionHighlightColor != oldValue && isFirstResponder {
                textViewController.layoutManager.selectionHighlightColor = selectionHighlightColor
                updateSelectedRectangles()
            }
        }
    }
    /// The color of the selection highlight when view is not first responder.
    public var unemphasizedSelectionHighlightColor: NSColor = .unemphasizedSelectedTextBackgroundColor {
        didSet {
            if unemphasizedSelectionHighlightColor != oldValue && !isFirstResponder {
                textViewController.layoutManager.selectionHighlightColor = unemphasizedSelectionHighlightColor
                updateSelectedRectangles()
            }
        }
    }
    /// The object that the document uses to support undo/redo operations.
    override open var undoManager: UndoManager? {
        textViewController.timedUndoManager
    }

    private(set) lazy var textViewController = TextViewController(textView: self, scrollView: scrollView)
    let scrollContentView = FlippedView()

    private let scrollView: NSScrollView
    private let caretView = CaretView()
    private let selectionViewReuseQueue = ViewReuseQueue<String, LineSelectionView>()
    private var menuItemTargets: [MenuItemTarget] = []
    // Autoscroll support for text selection
    var autoscrollTimer: Timer?
    var currentDragEvent: NSEvent?
    // Hover tooltip support
    var hoverTrackingArea: NSTrackingArea?
    var lastHoveredWordRange: NSRange?
    private var isWindowKey = false {
        didSet {
            if isWindowKey != oldValue {
                updateCaretVisibility()
            }
        }
    }
    
    private var shouldBeginEditing: Bool {
        guard isEditable else {
            return false
        }
        if let editorDelegate = editorDelegate {
            return editorDelegate.textViewShouldBeginEditing(self)
        } else {
            return true
        }
    }
    private var shouldEndEditing: Bool {
        if let editorDelegate = editorDelegate {
            return editorDelegate.textViewShouldEndEditing(self)
        } else {
            return true
        }
    }

    /// Create a new text view.
    public convenience init() {
        self.init(scrollView: NSScrollView())
    }

    /// Create a new text view that scrolls its content in the given scroll view.
    /// - Parameter scrollView: The scroll view to use, for example a subclass that installs custom scrollers.
    public init(scrollView: NSScrollView) {
        self.scrollView = scrollView
        super.init(frame: .zero)
        setup()
    }

    /// Create a new text view from a XIB or Storyboard.
    public required init?(coder: NSCoder) {
        scrollView = NSScrollView()
        super.init(coder: coder)
        setup()
    }

    private func setup() {
        textViewController.delegate = self
        textViewController.selectedRange = NSRange(location: 0, length: 0)
        textViewController.layoutManager.selectionHighlightColor = selectionHighlightColor
        scrollView.borderType = .noBorder
        scrollView.drawsBackground = false
        scrollView.documentView = scrollContentView
        scrollView.contentView.postsBoundsChangedNotifications = true
        scrollView.contentView.postsFrameChangedNotifications = true
        scrollContentView.addSubview(textViewController.layoutManager.linesContainerView)
        scrollContentView.addSubview(caretView)
        scrollView.addSubview(textViewController.layoutManager.gutterContainerView)
        addSubview(textViewController.layoutManager.lineSelectionBackgroundView)
        addSubview(scrollView)
        setNeedsLayout()
        setupWindowObservers()
        setupScrollViewBoundsDidChangeObserver()
        setupScrollViewFrameDidChangeObserver()
        setupMenu()
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    /// Notifies the receiver that it's about to become first responder in its NSWindow.
    @discardableResult
    override open func becomeFirstResponder() -> Bool {
        guard super.becomeFirstResponder() else {
            return false
        }
        textViewController.layoutManager.selectionHighlightColor = selectionHighlightColor
        needsLayout = true
        if shouldBeginEditing {
            isEditing = true
            editorDelegate?.textViewDidBeginEditing(self)
        }
        // Notify find controller that this text view is now focused
        notifyFindControllerDidBecomeFocused()
        return true
    }

    /// Notifies the receiver that it's been asked to relinquish its status as first responder in its window.
    @discardableResult
    override open func resignFirstResponder() -> Bool {
        guard super.resignFirstResponder() else {
            return false
        }
        textViewController.layoutManager.selectionHighlightColor = unemphasizedSelectionHighlightColor
        needsLayout = true
        if shouldEndEditing {
            isEditing = false
            editorDelegate?.textViewDidEndEditing(self)
        }
        return true
    }

    /// Informs the view's subviews that the view's bounds rectangle size has changed.
    /// - Parameter oldSize: The previous size of the view's bounds rectangle.
    override public func resizeSubviews(withOldSize oldSize: NSSize) {
        super.resizeSubviews(withOldSize: oldSize)
        scrollView.frame = bounds
        textViewController.viewport = CGRect(origin: scrollView.contentOffset, size: frame.size)
        textViewController.scrollViewSize = scrollView.frame.size
        textViewController.layoutIfNeeded()
        textViewController.handleContentSizeUpdateIfNeeded()
        textViewController.updateScrollerVisibility()
        updateCaretFrame()
        updateSelectedRectangles()
    }

    /// Perform layout in concert with the constraint-based layout system.
    open override func layout() {
        super.layout()
        textViewController.layoutIfNeeded()
        updateCaretFrame()
        updateSelectedRectangles()
    }

    /// Informs the view that it has been added to a new view hierarchy.
    override public func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        textViewController.performFullLayoutIfNeeded()
        windowKeyStateDidChange()
    }
    
    override public func viewWillMove(toSuperview newSuperview: NSView?) {
        super.viewWillMove(toSuperview: newSuperview)
        windowKeyStateDidChange()
    }
    
    /// Overridden by subclasses to define their default cursor rectangles.
    override public func resetCursorRects() {
        super.resetCursorRects()
        addCursorRect(bounds, cursor: .iBeam)
    }

    /// Sets the current _state_ of the editor. The state contains the text to be displayed by the editor and
    /// various additional information about the text that the editor needs to show the text.
    ///
    /// It is safe to create an instance of <code>TextViewState</code> in the background, and as such it can be
    /// created before presenting the editor to the user, e.g. when opening the document from an instance of
    /// <code>UIDocumentBrowserViewController</code>.
    ///
    /// This is the preferred way to initially set the text, language and theme on the <code>TextView</code>.
    /// - Parameter state: The new state to be used by the editor.
    /// - Parameter addUndoAction: Whether the state change can be undone. Defaults to false.
    public func setState(_ state: TextViewState, addUndoAction: Bool = false) {
        textViewController.setState(state, addUndoAction: addUndoAction)
        refreshFindPanelSearch()
        // Layout to ensure the selection erctangles and caret as correctly placed.
        setNeedsLayout()
        layoutIfNeeded()
    }

    /// Returns the syntax node at the specified location in the document.
    ///
    /// This can be used with character pairs to determine if a pair should be inserted or not.
    /// For example, a character pair consisting of two quotes (") to surround a string, should probably not be
    /// inserted when the quote is typed while the caret is already inside a string.
    ///
    /// This requires a language to be set on the editor.
    /// - Parameter location: A location in the document.
    /// - Returns: The syntax node at the location.
    public func syntaxNode(at location: Int) -> SyntaxNode? {
        textViewController.syntaxNode(at: location)
    }

    /// Returns the text in the specified range.
    /// - Parameter range: A range of text in the document.
    /// - Returns: The substring that falls within the specified range.
    public func text(in range: NSRange) -> String? {
        textViewController.text(in: range)
    }

    /// Search for the specified query in the text view.
    ///
    /// The code below shows how a ``SearchQuery`` can be constructed and passed to ``search(for:)``.
    ///
    /// ```swift
    /// let query = SearchQuery(text: "foo", matchMethod: .contains, isCaseSensitive: false)
    /// let results = textView.search(for: query)
    /// ```
    ///
    /// - Parameter query: Query to find matches for.
    /// - Returns: Results matching the query.
    public func search(for query: SearchQuery) -> [SearchResult] {
        let searchController = SearchController(stringView: textViewController.stringView)
        searchController.delegate = self
        return searchController.search(for: query)
    }

    /// Search for the specified query and return results that take a replacement string into account.
    ///
    /// When searching for a regular expression this function will perform pattern matching and take the matched groups into account in the returned results.
    ///
    /// The code below shows how a ``SearchQuery`` can be constructed and passed to ``search(for:replacingMatchesWith:)`` and how the returned search results can be used to perform a replace operation.
    ///
    /// ```swift
    /// let query = SearchQuery(text: "foo", matchMethod: .contains, isCaseSensitive: false)
    /// let results = textView.search(for: query, replacingMatchesWith: "bar")
    /// let replacements = results.map { BatchReplaceSet.Replacement(range: $0.range, text: $0.replacementText) }
    /// let batchReplaceSet = BatchReplaceSet(replacements: replacements)
    /// textView.replaceText(in: batchReplaceSet)
    /// ```
    ///
    /// - Parameters:
    ///   - query: Query to find matches for.
    ///   - replacementString: String to replace matches with. Can refer to groups in a regular expression using $0, $1, $2 etc.
    /// - Returns: Results matching the query.
    public func search(for query: SearchQuery, replacingMatchesWith replacementString: String) -> [SearchReplaceResult] {
        let searchController = SearchController(stringView: textViewController.stringView)
        searchController.delegate = self
        return searchController.search(for: query, replacingMatchesWith: replacementString)
    }

    /// Replaces the text in the specified matches.
    /// - Parameters:
    ///   - batchReplaceSet: Set of ranges to replace with a text.
    public func replaceText(in batchReplaceSet: BatchReplaceSet) {
        textViewController.replaceText(in: batchReplaceSet)
    }

    /// Returns a peek into the text view's underlying attributed string.
    /// - Parameter range: Range of text to include in text view. The returned result may span a larger range than the one specified.
    /// - Returns: Text preview containing the specified range.
    public func textPreview(containing range: NSRange) -> TextPreview? {
        textViewController.layoutManager.textPreview(containing: range)
    }

    /// Selects a highlighted range behind the selected range if possible.
    public func selectPreviousHighlightedRange() {
        textViewController.highlightNavigationController.selectPreviousRange()
    }

    /// Selects a highlighted range after the selected range if possible.
    public func selectNextHighlightedRange() {
        textViewController.highlightNavigationController.selectNextRange()
    }

    /// Selects the highlighed range at the specified index.
    /// - Parameter index: Index of highlighted range to select.
    public func selectHighlightedRange(at index: Int) {
        textViewController.highlightNavigationController.selectRange(at: index)
    }

    /// Sets highlighted ranges for a specific category.
    /// - Parameters:
    ///   - ranges: The highlighted ranges to set.
    ///   - category: The category to set ranges for.
    public func setHighlightedRanges(_ ranges: [HighlightedRange], forCategory category: HighlightCategory) {
        textViewController.setHighlightedRanges(ranges, forCategory: category)
    }

    /// Returns highlighted ranges for a specific category.
    /// - Parameter category: The category to get ranges for.
    /// - Returns: Array of highlighted ranges in the specified category.
    public func highlightedRanges(forCategory category: HighlightCategory) -> [HighlightedRange] {
        textViewController.highlightedRanges(forCategory: category)
    }

    /// Removes all highlighted ranges in a specific category.
    /// - Parameter category: The category to remove ranges from.
    public func removeHighlights(forCategory category: HighlightCategory) {
        textViewController.removeHighlights(forCategory: category)
    }

    /// Synchronously displays the visible lines. This can be used to immediately update the visible lines after setting the theme. Use with caution as redisplaying the visible lines can be a costly operation.
    public func redisplayVisibleLines() {
        textViewController.layoutManager.redisplayVisibleLines()
    }

    /// Scrolls the text view to reveal the text in the specified range.
    ///
    /// The function will scroll the text view as little as possible while revealing as much as possible of the specified range. It is not guaranteed that the entire range is visible after performing the scroll.
    ///
    /// - Parameters:
    ///   - range: The range of text to scroll into view.
    public func scrollRangeToVisible(_ range: NSRange) {
        textViewController.scrollRangeToVisible(range)
    }

    /// Replaces the text that is in the specified range.
    /// - Parameters:
    ///   - range: A range of text in the document.
    ///   - text: A string to replace the text in range.
    public func replace(_ range: NSRange, withText text: String) {
        textViewController.replaceText(in: range, with: text)
    }

    /// Replaces the text in the specified range as part of loading content, not as an edit made by the user.
    ///
    /// The text is inserted without changing its line endings. The change can't be undone, isn't reported to the delegate, and doesn't scroll. A selection after the range moves along with its text.
    /// - Parameters:
    ///   - range: A range of text in the document.
    ///   - text: A string to replace the text in range.
    public func updateContent(in range: NSRange, with text: String) {
        textViewController.updateContent(in: range, with: text)
    }

    /// Implemented to override the default action of enabling or disabling a specific menu item.
    /// - Parameter menuItem: An NSMenuItem object that represents the menu item.
    /// - Returns: `true` to enable menuItem, `false` to disable it.
    public func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        if menuItem.action == #selector(copy(_:)) {
            return selectedRange().length > 0
        } else if menuItem.action == #selector(cut(_:)) {
            return isEditable && selectedRange().length > 0
        } else if menuItem.action == #selector(paste(_:)) {
            return isEditable && NSPasteboard.general.canReadItem(withDataConformingToTypes: [UTType.plainText.identifier])
        } else if menuItem.action == #selector(selectAll(_:)) {
            return !text.isEmpty
        } else if menuItem.action == #selector(undo(_:)) {
            return isEditable && undoManager?.canUndo ?? false
        } else if menuItem.action == #selector(redo(_:)) {
            return isEditable && undoManager?.canRedo ?? false
        } else if menuItem.action == #selector(showFindPanel(_:)) {
            return true
        } else if menuItem.action == #selector(findNext(_:)) || menuItem.action == #selector(findPrevious(_:)) {
            // These are enabled if there are search results
            return true
        } else if menuItem.action == #selector(performTextFinderAction(_:)) {
            switch NSTextFinder.Action(rawValue: menuItem.tag) {
            case .showReplaceInterface, .replace, .replaceAndFind, .replaceAll, .replaceAllInSelection:
                return isEditable
            default:
                return true
            }
        } else if menuItem.action == #selector(uppercaseWord(_:)) ||
                  menuItem.action == #selector(lowercaseWord(_:)) ||
                  menuItem.action == #selector(capitalizeWord(_:)) {
            // Enable transformations only if text is selected and editable
            return isEditable && selectedRange().length > 0
        } else {
            return true
        }
    }
}

// MARK: - Window
private extension TextView {
    private func setupWindowObservers() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(windowKeyStateDidChange),
            name: NSWindow.didBecomeKeyNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(windowKeyStateDidChange),
            name: NSWindow.didResignKeyNotification,
            object: nil
        )
    }

    @objc private func windowKeyStateDidChange() {
        isWindowKey = window?.isKeyWindow ?? false
    }
}

// MARK: - Scrolling
private extension TextView {
    private func setupScrollViewBoundsDidChangeObserver() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(scrollViewBoundsDidChange),
            name: NSView.boundsDidChangeNotification,
            object: scrollView.contentView
        )
    }

    private func setupScrollViewFrameDidChangeObserver() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(scrollViewFrameDidChange),
            name: NSView.frameDidChangeNotification,
            object: scrollView.contentView
        )
    }

    @objc private func scrollViewBoundsDidChange() {
        textViewController.viewport = CGRect(origin: scrollView.contentOffset, size: frame.size)
        textViewController.layoutIfNeeded()
    }

    @objc private func scrollViewFrameDidChange() {
        textViewController.updateScrollerVisibility()
        setNeedsLayout()
    }

    private func scrollToVisibleLocationIfNeeded() {
        if isAutomaticScrollEnabled, let newRange = textViewController.selectedRange, newRange.length == 0 {
            textViewController.scrollLocationToVisible(newRange.location, applyScrollPadding: false)
        }
    }
}

// MARK: - Caret
private extension TextView {
    private func updateCaretFrame() {
        let caretRectFactory = CaretRectFactory(
            stringView: textViewController.stringView,
            lineManager: textViewController.lineManager,
            lineControllerStorage: textViewController.lineControllerStorage,
            gutterWidthService: textViewController.gutterWidthService,
            textContainerInset: textContainerInset
        )
        let selectedRange = selectedRange()
        caretView.frame = caretRectFactory.caretRect(at: selectedRange.upperBound, allowMovingCaretToNextLineFragment: true)
    }

    private func updateCaretVisibility() {
        if isWindowKey && isEditing && selectedRange().length == 0 {
            caretView.isHidden = false
            caretView.isBlinkingEnabled = true
            caretView.delayBlinkIfNeeded()
        } else {
            caretView.isHidden = true
            caretView.isBlinkingEnabled = false
        }
    }
}

// MARK: - Selection
private extension TextView {
    private func updateSelectedRectangles() {
        let selectedRange = selectedRange()
        guard selectedRange.length != 0 else {
            removeAllLineSelectionViews()
            return
        }
        let caretRectFactory = CaretRectFactory(
            stringView: textViewController.stringView,
            lineManager: textViewController.lineManager,
            lineControllerStorage: textViewController.lineControllerStorage,
            gutterWidthService: textViewController.gutterWidthService,
            textContainerInset: textContainerInset
        )
        let selectionRectFactory = SelectionRectFactory(
            lineManager: textViewController.lineManager,
            gutterWidthService: textViewController.gutterWidthService,
            contentSizeService: textViewController.contentSizeService,
            caretRectFactory: caretRectFactory,
            textContainerInset: textContainerInset,
            lineHeightMultiplier: lineHeightMultiplier
        )
        let selectionRects = selectionRectFactory.selectionRects(in: selectedRange)
        addLineSelectionViews(for: selectionRects)
    }

    private func removeAllLineSelectionViews() {
        for (_, view) in selectionViewReuseQueue.visibleViews {
            view.removeFromSuperview()
        }
        let keys = Set(selectionViewReuseQueue.visibleViews.keys)
        selectionViewReuseQueue.enqueueViews(withKeys: keys)
    }

    private func addLineSelectionViews(for selectionRects: [TextSelectionRect]) {
        var appearedViewKeys = Set<String>()
        for (idx, selectionRect) in selectionRects.enumerated() {
            let key = String(describing: idx)
            let view = selectionViewReuseQueue.dequeueView(forKey: key)
            view.frame = selectionRect.rect
            view.wantsLayer = true
            view.backgroundColor = isFirstResponder ? selectionHighlightColor : unemphasizedSelectionHighlightColor
            scrollContentView.addSubview(view, positioned: .below, relativeTo: nil)
            appearedViewKeys.insert(key)
        }
        let disappearedViewKeys = Set(selectionViewReuseQueue.visibleViews.keys).subtracting(appearedViewKeys)
        selectionViewReuseQueue.enqueueViews(withKeys: disappearedViewKeys)
    }
}

// MARK: - Menu
private extension TextView {
    private func setupMenu() {
        menu = NSMenu()
        menu?.addItem(withTitle: L10n.Menu.ItemTitle.cut, action: #selector(cut(_:)), keyEquivalent: "x")
        menu?.addItem(withTitle: L10n.Menu.ItemTitle.copy, action: #selector(copy(_:)), keyEquivalent: "c")
        menu?.addItem(withTitle: L10n.Menu.ItemTitle.paste, action: #selector(paste(_:)), keyEquivalent: "v")
        menu?.addItem(.separator())
        menu?.addItem(withTitle: L10n.Menu.ItemTitle.selectAll, action: #selector(selectAll(_:)), keyEquivalent: "a")
        menu?.addItem(.separator())
        let findItem = NSMenuItem(title: L10n.Menu.ItemTitle.find, action: #selector(performTextFinderAction(_:)), keyEquivalent: "f")
        findItem.tag = NSTextFinder.Action.showFindInterface.rawValue
        findItem.image = NSImage(systemSymbolName: "doc.text.magnifyingglass", accessibilityDescription: nil)
        menu?.addItem(findItem)
        let findNextItem = NSMenuItem(title: L10n.Menu.ItemTitle.findNext, action: #selector(performTextFinderAction(_:)), keyEquivalent: "g")
        findNextItem.tag = NSTextFinder.Action.nextMatch.rawValue
        menu?.addItem(findNextItem)
        let findPreviousItem = NSMenuItem(title: L10n.Menu.ItemTitle.findPrevious, action: #selector(performTextFinderAction(_:)), keyEquivalent: "G")
        findPreviousItem.tag = NSTextFinder.Action.previousMatch.rawValue
        menu?.addItem(findPreviousItem)
        if !customMenuItems.isEmpty {
            menu?.addItem(.separator())
            menuItemTargets = []
            for item in customMenuItems {
                let target = MenuItemTarget(textView: self, handler: item.action)
                menuItemTargets.append(target)
                let nsMenuItem = NSMenuItem(
                    title: item.title,
                    action: #selector(MenuItemTarget.performAction(_:)),
                    keyEquivalent: item.keyEquivalent
                )
                nsMenuItem.target = target
                nsMenuItem.image = item.image
                menu?.addItem(nsMenuItem)
            }
        }
    }
}

// MARK: - TextViewControllerDelegate
extension TextView: TextViewControllerDelegate {
    func textViewControllerDidChangeText(_ textViewController: TextViewController) {
        caretView.delayBlinkIfNeeded()
        updateCaretFrame()
        refreshFindPanelSearch()
        editorDelegate?.textViewDidChange(self)
    }

    func textViewController(_ textViewController: TextViewController, didChangeSelectedRange selectedRange: NSRange?) {
        layoutIfNeeded()
        caretView.delayBlinkIfNeeded()
        updateCaretVisibility()
        scrollToVisibleLocationIfNeeded()
        editorDelegate?.textViewDidChangeSelection(self)
    }
}

// MARK: - SearchControllerDelegate
extension TextView: SearchControllerDelegate {
    func searchController(_ searchController: SearchController, linePositionAt location: Int) -> LinePosition? {
        textViewController.lineManager.linePosition(at: location)
    }
}

private class MenuItemTarget: NSObject {
    weak var textView: TextView?
    let handler: (String) -> Void
    init(textView: TextView, handler: @escaping (String) -> Void) {
        self.textView = textView
        self.handler = handler
    }
    @objc func performAction(_ sender: Any?) {
        guard let textView else { return }
        let range = textView.selectedRange()
        let selectedText = textView.text(in: range) ?? ""
        handler(selectedText)
    }
}
#endif
