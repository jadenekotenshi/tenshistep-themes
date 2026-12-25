#pragma once
#include <QProxyStyle>
#include <QStylePlugin>

class TenshiStyle : public QProxyStyle
{
    Q_OBJECT
public:
    TenshiStyle();
    using QProxyStyle::polish;
    void polish(QPalette &pal) override;
    void unpolish(QWidget *w) override;
    bool eventFilter(QObject *o, QEvent *e) override;
    void polish(QWidget *w) override;
    QPalette standardPalette() const override;
    int pixelMetric(PixelMetric m, const QStyleOption *o, const QWidget *w) const override;
    int styleHint(StyleHint h, const QStyleOption *o, const QWidget *w, QStyleHintReturn *d) const override;
    QSize sizeFromContents(ContentsType t, const QStyleOption *o, const QSize &s, const QWidget *w) const override;
    QRect subControlRect(ComplexControl c, const QStyleOptionComplex *o, SubControl s, const QWidget *w) const override;
    QRect subElementRect(SubElement e, const QStyleOption *o, const QWidget *w) const override;
private Q_SLOTS:
    void globalSettingsChanged(int type, int arg);

public:
    void drawPrimitive(PrimitiveElement e, const QStyleOption *o, QPainter *p, const QWidget *w) const override;
    void drawControl(ControlElement e, const QStyleOption *o, QPainter *p, const QWidget *w) const override;
    void drawComplexControl(ComplexControl c, const QStyleOptionComplex *o, QPainter *p, const QWidget *w) const override;
};

class TenshiStylePlugin : public QStylePlugin
{
    Q_OBJECT
#ifdef TENSHISTEP_METAL
    Q_PLUGIN_METADATA(IID QStyleFactoryInterface_iid FILE "tenshistep-metal.json")
    static constexpr const char *Key = "tenshistep-metal";
#else
    Q_PLUGIN_METADATA(IID QStyleFactoryInterface_iid FILE "tenshistep.json")
    static constexpr const char *Key = "tenshistep";
#endif
public:
    QStyle *create(const QString &key) override
    {
        return key.compare(QLatin1String(Key), Qt::CaseInsensitive) ? nullptr : new TenshiStyle;
    }
};
