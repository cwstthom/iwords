import UIKit

final class MainViewController: UIViewController {
    private enum Direction: Int { case latin, english }
    private struct Search: Equatable { let text: String; let direction: Direction }

    private let searchController = UISearchController(searchResultsController: nil)
    private let directionControl = UISegmentedControl(items: ["Latin → English", "English → Latin"])
    private let textView = UITextView()
    private let statusLabel = UILabel()
    private let spinner = UIActivityIndicatorView(style: .large)
    private var engine: WhitakersWords?
    private var history: [Search] = []
    private var historyIndex = -1
    private var currentText = ""
    private var showInflections = true
    private var fontSize: CGFloat = 15 { didSet { applyFont() } }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "iWords"
        view.backgroundColor = .systemBackground
        configureSearch()
        configureContent()
        configureToolbar()
        loadDictionary()
    }

    private func configureSearch() {
        searchController.searchBar.delegate = self
        searchController.searchBar.placeholder = "Enter Latin text"
        searchController.searchBar.autocapitalizationType = .none
        searchController.searchBar.autocorrectionType = .no
        searchController.obscuresBackgroundDuringPresentation = false
        navigationItem.searchController = searchController
        navigationItem.hidesSearchBarWhenScrolling = false
        definesPresentationContext = true

        directionControl.selectedSegmentIndex = 0
        directionControl.addTarget(self, action: #selector(directionChanged), for: .valueChanged)
        directionControl.translatesAutoresizingMaskIntoConstraints = false
    }

    private func configureContent() {
        textView.translatesAutoresizingMaskIntoConstraints = false
        textView.isEditable = false
        textView.isSelectable = true
        textView.alwaysBounceVertical = true
        textView.textContainerInset = UIEdgeInsets(top: 18, left: 14, bottom: 28, right: 14)
        textView.adjustsFontForContentSizeCategory = true
        applyFont()

        statusLabel.translatesAutoresizingMaskIntoConstraints = false
        statusLabel.text = "Loading Whitaker's Words…"
        statusLabel.textColor = .secondaryLabel
        statusLabel.textAlignment = .center
        statusLabel.numberOfLines = 0
        statusLabel.font = .preferredFont(forTextStyle: .body)
        spinner.translatesAutoresizingMaskIntoConstraints = false
        spinner.startAnimating()

        view.addSubview(directionControl)
        view.addSubview(textView)
        view.addSubview(statusLabel)
        view.addSubview(spinner)
        NSLayoutConstraint.activate([
            directionControl.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
            directionControl.leadingAnchor.constraint(equalTo: view.layoutMarginsGuide.leadingAnchor),
            directionControl.trailingAnchor.constraint(equalTo: view.layoutMarginsGuide.trailingAnchor),
            directionControl.heightAnchor.constraint(equalToConstant: 34),
            textView.topAnchor.constraint(equalTo: directionControl.bottomAnchor, constant: 6),
            textView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            textView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            textView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            statusLabel.centerYAnchor.constraint(equalTo: textView.centerYAnchor),
            statusLabel.leadingAnchor.constraint(equalTo: view.layoutMarginsGuide.leadingAnchor),
            statusLabel.trailingAnchor.constraint(equalTo: view.layoutMarginsGuide.trailingAnchor),
            spinner.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            spinner.bottomAnchor.constraint(equalTo: statusLabel.topAnchor, constant: -18)
        ])
    }

    private func configureToolbar() {
        navigationController?.setToolbarHidden(false, animated: false)

        let backButton = UIBarButtonItem(
            barButtonSystemItem: .rewind,
            target: self,
            action: #selector(back)
        )
        backButton.accessibilityLabel = "Back"

        let forwardButton = UIBarButtonItem(
            barButtonSystemItem: .fastForward,
            target: self,
            action: #selector(forward)
        )
        forwardButton.accessibilityLabel = "Forward"

        let smallerButton = UIBarButtonItem(
            title: "A−",
            style: .plain,
            target: self,
            action: #selector(smallerText)
        )
        smallerButton.accessibilityLabel = "Smaller Text"

        let largerButton = UIBarButtonItem(
            title: "A+",
            style: .plain,
            target: self,
            action: #selector(largerText)
        )
        largerButton.accessibilityLabel = "Larger Text"

        let historyButton = UIBarButtonItem(
            barButtonSystemItem: .bookmarks,
            target: self,
            action: #selector(showHistory(_:))
        )
        historyButton.accessibilityLabel = "Search History"

        let shareButton = UIBarButtonItem(
            barButtonSystemItem: .action,
            target: self,
            action: #selector(share)
        )

        let firstSpace = UIBarButtonItem(barButtonSystemItem: .flexibleSpace, target: nil, action: nil)
        let secondSpace = UIBarButtonItem(barButtonSystemItem: .flexibleSpace, target: nil, action: nil)
        let items: [UIBarButtonItem] = [
            backButton,
            forwardButton,
            firstSpace,
            smallerButton,
            largerButton,
            secondSpace,
            historyButton,
            shareButton
        ]
        setToolbarItems(items, animated: false)

        let optionsButton = UIBarButtonItem(
            title: "Options",
            menu: optionsMenu()
        )
        navigationItem.rightBarButtonItem = optionsButton
        updateButtons()
    }

    private func loadDictionary() {
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            do {
                let engine = try WhitakersWords(bundle: .main)
                DispatchQueue.main.async {
                    self?.engine = engine
                    self?.spinner.stopAnimating()
                    self?.statusLabel.text = "Enter a word or Latin passage to look it up."
                    self?.searchController.searchBar.isUserInteractionEnabled = true
                }
            } catch {
                DispatchQueue.main.async {
                    self?.spinner.stopAnimating()
                    self?.statusLabel.text = "The dictionary could not be loaded.\n\n\(error.localizedDescription)"
                    self?.searchController.searchBar.isUserInteractionEnabled = false
                }
            }
        }
    }

    private func lookup(_ raw: String, direction: Direction? = nil, addToHistory: Bool = true) {
        let query = sanitize(raw)
        guard !query.isEmpty, let engine else { return }
        let direction = direction ?? Direction(rawValue: directionControl.selectedSegmentIndex) ?? .latin
        directionControl.selectedSegmentIndex = direction.rawValue
        searchController.searchBar.text = query
        searchController.isActive = false
        spinner.startAnimating()
        statusLabel.isHidden = true
        textView.text = ""

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            var options = LookupOptions()
            options.fixMode = .always
            let result = engine.lookup(query, direction: direction == .latin ? .latinToEnglish : .englishToLatin, options: options)
            var format = WordsFormatOptions.ada
            format.showDictionaryForms = true
            let rendered: String
            if self?.showInflections == true {
                rendered = WordsFormatter.text(result, options: format)
            } else {
                let meanings = result.analyses.map { $0.entry.meaning }
                rendered = meanings.reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }.joined(separator: "\n\n")
            }
            DispatchQueue.main.async {
                guard let self else { return }
                self.spinner.stopAnimating()
                self.currentText = rendered
                self.textView.text = rendered
                self.statusLabel.text = result.analyses.isEmpty ? "No results for “\(query)”." : nil
                self.statusLabel.isHidden = !result.analyses.isEmpty
                if addToHistory { self.record(Search(text: query, direction: direction)) }
                self.updateButtons()
            }
        }
    }

    private func record(_ search: Search) {
        if historyIndex + 1 < history.count { history.removeSubrange((historyIndex + 1)..<history.count) }
        if history.last != search { history.append(search) }
        if history.count > 100 { history.removeFirst(history.count - 100) }
        historyIndex = history.count - 1
    }

    private func optionsMenu() -> UIMenu {
        let inflections = UIAction(title: "Show inflections", image: UIImage(systemName: "text.alignleft"), state: showInflections ? .on : .off) { [weak self] _ in
            guard let self else { return }
            self.showInflections.toggle()
            self.navigationItem.rightBarButtonItem?.menu = self.optionsMenu()
            if let text = self.searchController.searchBar.text, !text.isEmpty { self.lookup(text, addToHistory: false) }
        }
        let clear = UIAction(title: "Clear History", image: UIImage(systemName: "trash"), attributes: .destructive) { [weak self] _ in
            self?.history.removeAll(); self?.historyIndex = -1; self?.updateButtons()
        }
        return UIMenu(children: [inflections, clear])
    }

    private func sanitize(_ value: String) -> String {
        value.components(separatedBy: .whitespacesAndNewlines).filter { !$0.isEmpty }.joined(separator: " ")
    }

    private func applyFont() { textView.font = .monospacedSystemFont(ofSize: fontSize, weight: .regular) }
    private func updateButtons() {
        toolbarItems?[0].isEnabled = historyIndex > 0
        toolbarItems?[1].isEnabled = historyIndex >= 0 && historyIndex + 1 < history.count
        toolbarItems?.last?.isEnabled = !currentText.isEmpty
    }

    @objc private func directionChanged() {
        searchController.searchBar.placeholder = directionControl.selectedSegmentIndex == 0 ? "Enter Latin text" : "Enter an English word"
        if let query = searchController.searchBar.text, !query.isEmpty { lookup(query) }
    }
    @objc private func back() { guard historyIndex > 0 else { return }; historyIndex -= 1; let item = history[historyIndex]; lookup(item.text, direction: item.direction, addToHistory: false); updateButtons() }
    @objc private func forward() { guard historyIndex + 1 < history.count else { return }; historyIndex += 1; let item = history[historyIndex]; lookup(item.text, direction: item.direction, addToHistory: false); updateButtons() }
    @objc private func smallerText() { fontSize = max(11, fontSize - 1) }
    @objc private func largerText() { fontSize = min(28, fontSize + 1) }
    @objc private func share() { guard !currentText.isEmpty else { return }; present(UIActivityViewController(activityItems: [currentText], applicationActivities: nil), animated: true) }
    @objc private func showHistory(_ sender: UIBarButtonItem) {
        let alert = UIAlertController(title: "Search History", message: history.isEmpty ? "No searches yet." : nil, preferredStyle: .actionSheet)
        history.reversed().prefix(20).forEach { item in alert.addAction(UIAlertAction(title: item.text, style: .default) { [weak self] _ in self?.lookup(item.text, direction: item.direction) }) }
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.popoverPresentationController?.barButtonItem = sender
        present(alert, animated: true)
    }
}

extension MainViewController: UISearchBarDelegate {
    func searchBarSearchButtonClicked(_ searchBar: UISearchBar) { lookup(searchBar.text ?? "") }
}
