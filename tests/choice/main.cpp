#include <QDir>
#include <QFile>
#include <QQmlEngine>
#include <QTemporaryDir>
#include <QtQuickTest>

#include "keyboards.h"

// What the tests write where the keyboards announce themselves
class Files : public QObject
{
    Q_OBJECT
    Q_PROPERTY(bool recognizer READ recognizer CONSTANT)
    Q_PROPERTY(QString directory READ directory CONSTANT)
public:
    explicit Files(const QString &directory) : m_directory(directory) {}
    bool recognizer() const { return qgetenv("RECOGNIZER") == "yes"; }
    QString directory() const { return m_directory; }
    Q_INVOKABLE void write(const QString &name, const QString &text)
    {
        QFile file(m_directory + QLatin1Char('/') + name);
        if (file.open(QIODevice::WriteOnly))
            file.write(text.toUtf8());
    }
    Q_INVOKABLE void clear()
    {
        QDir dir(m_directory);
        for (const QString &name : dir.entryList(QDir::Files))
            dir.remove(name);
    }
    Q_INVOKABLE void setLocale(const QString &name) { QLocale::setDefault(QLocale(name)); }

private:
    QString m_directory;
};

class Specs : public QObject
{
    Q_OBJECT
    Q_PROPERTY(bool hasRoundScreen MEMBER round CONSTANT)
    Q_PROPERTY(int flatTireHeight MEMBER tire CONSTANT)
public:
    bool round = true;
    int tire = 0;
};

class Setup : public QObject
{
    Q_OBJECT
public slots:
    void qmlEngineAvailable(QQmlEngine *)
    {
        const QString path = m_directory.path();
        qmlRegisterSingletonType<Keyboards>("org.asteroid.utils", 1, 0, "Keyboards", [path](QQmlEngine *, QJSEngine *) -> QObject * { return new Keyboards(path); });
        qmlRegisterSingletonType<Specs>("org.asteroid.utils", 1, 0, "DeviceSpecs", [](QQmlEngine *, QJSEngine *) -> QObject * { return new Specs; });
        qmlRegisterSingletonType<Files>("Files", 1, 0, "Files", [path](QQmlEngine *, QJSEngine *) -> QObject * { return new Files(path); });
    }

private:
    QTemporaryDir m_directory;
};

QUICK_TEST_MAIN_WITH_SETUP(choice, Setup)
#include "main.moc"
