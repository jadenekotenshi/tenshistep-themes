// Every themed control in one window.
#include <QtWidgets>
int main(int c, char **v)
{
    QApplication a(c, v);
    QMainWindow w; w.setWindowTitle("Gallery");
    auto m = w.menuBar()->addMenu("&File"); m->addAction("&New", QKeySequence::New, [] {}); m->addAction("&Open...", QKeySequence::Open, [] {});
    m->addSeparator(); auto k = m->addAction("Show &Ruler"); k->setCheckable(true); k->setChecked(true);
    m->addMenu("&Recent")->addAction("letter.rtf"); m->addAction("Disabled")->setEnabled(false); m->addAction("&Quit", QKeySequence::Quit, &a, &QApplication::quit);
    w.menuBar()->addMenu("&Edit"); w.menuBar()->addMenu("F&ormat"); w.menuBar()->addMenu("&Windows");
    auto *tabs = new QTabWidget; w.setCentralWidget(tabs); auto *p = new QWidget; tabs->addTab(p, "Controls"); auto *te = new QPlainTextEdit; te->setLineWrapMode(QPlainTextEdit::NoWrap); tabs->addTab(te, "Text");
    for (int i = 0; i < 60; ++i) te->appendPlainText(QString("Line %1 ").arg(i) + QString(160, QChar('x'))); tabs->addTab(new QWidget, "Colors");
    auto *g = new QGridLayout(p);
    auto *b = new QGroupBox("Options"); auto *bl = new QVBoxLayout(b);
    auto *c1 = new QCheckBox("Check box on"); c1->setChecked(true); bl->addWidget(c1); bl->addWidget(new QCheckBox("Check box off"));
    auto *r1 = new QRadioButton("Radio on"); r1->setChecked(true); bl->addWidget(r1); bl->addWidget(new QRadioButton("Radio off"));
    g->addWidget(b, 0, 0);
    auto *f = new QFormLayout; auto *cb = new QComboBox; cb->addItems({"Helvetica", "Times"}); auto *ce = new QComboBox; ce->setEditable(true); ce->addItem("Editable");
    f->addRow("Pop-up:", cb); f->addRow("Combo:", ce); f->addRow("Name:", new QLineEdit("jade")); auto *sp = new QSpinBox; sp->setValue(42); f->addRow("Size:", sp);
    g->addLayout(f, 0, 1);
    auto *s = new QSlider(Qt::Horizontal); s->setValue(40); g->addWidget(s, 1, 0); auto *pb = new QProgressBar; pb->setValue(55); g->addWidget(pb, 1, 1);
    auto *t = new QTreeWidget; t->setHeaderLabels({"Name", "Size", "Kind"}); t->setAlternatingRowColors(true);
    for (int i = 0; i < 30; ++i) new QTreeWidgetItem(t, {QString("File %1").arg(i), QString::number(i * 37), "Document"}); t->setCurrentItem(t->topLevelItem(2)); g->addWidget(t, 2, 0, 1, 2);
    auto *h = new QHBoxLayout; h->addStretch(); auto *d = new QPushButton("Disabled"); d->setEnabled(false); h->addWidget(d); h->addWidget(new QPushButton("Cancel"));
    auto *ok = new QPushButton("OK"); ok->setDefault(true); h->addWidget(ok); g->addLayout(h, 3, 0, 1, 2);
    if (qEnvironmentVariableIsSet("TEXT")) tabs->setCurrentIndex(1);
    w.resize(560, 560); w.show();
    if (qEnvironmentVariableIsSet("MENU")) QTimer::singleShot(1500, [&] { w.menuBar()->setActiveAction(m->menuAction()); });
    if (qEnvironmentVariableIsSet("EDIT")) QTimer::singleShot(500, [&] { auto i = t->topLevelItem(5); i->setFlags(i->flags() | Qt::ItemIsEditable); t->openPersistentEditor(i, 0); });
    if (qEnvironmentVariableIsSet("DARK")) QTimer::singleShot(500, [&] { QPalette d(QColor(0x40, 0x40, 0x40)); d.setColor(QPalette::Base, QColor(0x18, 0x18, 0x18)); d.setColor(QPalette::Text, Qt::white); a.setPalette(d); });
    return a.exec();
}
