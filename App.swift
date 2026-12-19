import SwiftUI
import UIKit
import AVFoundation
import Vision
import PDFKit
import PhotosUI
import CoreImage
import CoreImage.CIFilterBuiltins
import UniformTypeIdentifiers
import LocalAuthentication
import CoreText
import ImageIO

@main
struct ScannerApp: App {
    var body: some Scene { WindowGroup { RootView() } }
}

/// Переводы лежат прямо в коде. По умолчанию русский.
enum AppLanguage {
    static let supported = ["ru", "en", "es", "fr", "de", "it", "pt", "zh-Hans", "ja", "ar"]

    static var current: String {
        let selected = UserDefaults.standard.string(forKey: "appLanguage") ?? "ru"
        if selected == "system" {
            let preferred = Locale.preferredLanguages.first ?? "ru"
            let code = String(preferred.prefix(2))
            if code == "zh" { return "zh-Hans" }
            return supported.contains(code) ? code : "ru"
        }
        return supported.contains(selected) ? selected : "ru"
    }

    static func text(_ key: String) -> String {
        guard let values = translations[key] else { return key }
        return values[supported.firstIndex(of: current) ?? 0]
    }

    static func format(_ key: String, _ arguments: CVarArg...) -> String {
        String(format: text(key), arguments: arguments)
    }

    // порядок значений как в supported
    static let translations: [String: [String]] = [
        "library": ["Все сканы","All scans","Escaneos","Numérisations","Alle Scans","Scansioni","Digitalizações","全部扫描","すべて","كل المسوحات"],
        "start.scan": ["Сканировать","Scan","Escanear","Scanner","Scannen","Scansiona","Digitalizar","扫描","スキャン","مسح"],
        "privacy.link": ["Конфиденциальность","Privacy","Privacidad","Confidentialité","Datenschutz","Privacy","Privacidade","隐私","プライバシー","الخصوصية"],
        "support.link": ["Поддержка","Support","Ayuda","Assistance","Hilfe","Assistenza","Suporte","支持","サポート","الدعم"],
        "app.name": ["NPS", "NPS", "NPS", "NPS", "NPS", "NPS", "NPS", "NPS", "NPS", "NPS"],
        "add": ["Добавить", "Add", "Añadir", "Ajouter", "Hinzufügen", "Aggiungi", "Adicionar", "添加", "追加", "إضافة"],
        "alert.ok": ["ОК", "OK", "OK", "OK", "OK", "OK", "OK", "好", "OK", "حسنًا"],
        "app.error": ["Внимание", "Notice", "Aviso", "Attention", "Hinweis", "Avviso", "Aviso", "提示", "お知らせ", "تنبيه"],
        "apply": ["Применить", "Apply", "Aplicar", "Appliquer", "Anwenden", "Applica", "Aplicar", "应用", "適用", "تطبيق"],
        "black.white": ["Ч/Б", "B&W", "B/N", "N&B", "S/W", "B/N", "P&B", "黑白", "白黒", "أبيض وأسود"],
        "book": ["Книга", "Book", "Libro", "Livre", "Buch", "Libro", "Livro", "书本", "本", "كتاب"],
        "camera.mode.auto": ["Авто", "Auto", "Auto", "Auto", "Auto", "Auto", "Auto", "自动", "自動", "تلقائي"],
        "camera.mode.manual": ["Вручную", "Manual", "Manual", "Manuel", "Manuell", "Manuale", "Manual", "手动", "手動", "يدوي"],
        "camera.permission": ["Разреши камеру в Настройках iPhone", "Allow camera access in iPhone Settings", "Permite la cámara en Ajustes", "Autorisez la caméra dans Réglages", "Kamera in den Einstellungen erlauben", "Consenti la fotocamera in Impostazioni", "Permita a câmera nos Ajustes", "请在设置中允许使用相机", "設定でカメラを許可してください", "اسمح بالكاميرا من الإعدادات"],
        "cancel": ["Отмена", "Cancel", "Cancelar", "Annuler", "Abbrechen", "Annulla", "Cancelar", "取消", "キャンセル", "إلغاء"],
        "center": ["По центру", "Center", "Centro", "Centre", "Mitte", "Centro", "Centro", "居中", "中央", "الوسط"],
        "choose": ["Выбрать", "Select", "Elegir", "Choisir", "Auswählen", "Seleziona", "Selecionar", "选择", "選択", "تحديد"],
        "close": ["Закрыть", "Close", "Cerrar", "Fermer", "Schließen", "Chiudi", "Fechar", "关闭", "閉じる", "إغلاق"],
        "compress.action": ["Сжать", "Compress", "Comprimir", "Compresser", "Komprimieren", "Comprimi", "Comprimir", "压缩", "圧縮", "ضغط"],
        "compress.copy": ["Сжатая копия", "Compressed copy", "Copia comprimida", "Copie compressée", "Komprimierte Kopie", "Copia compressa", "Cópia compactada", "压缩副本", "圧縮コピー", "نسخة مضغوطة"],
        "continue": ["Продолжить", "Continue", "Continuar", "Continuer", "Weiter", "Continua", "Continuar", "继续", "続ける", "متابعة"],
        "crop.shape": ["Форма рамки", "Crop shape", "Crop shape", "Crop shape", "Crop shape", "Crop shape", "Crop shape", "Crop shape", "Crop shape", "Crop shape"],
        "crop.bend": ["Изгиб", "Curved", "Curved", "Curved", "Curved", "Curved", "Curved", "Curved", "Curved", "Curved"],
        "crop.rectangle": ["Прямоугольник 90°", "Rectangle 90°", "Rectangle 90°", "Rectangle 90°", "Rectangle 90°", "Rectangle 90°", "Rectangle 90°", "Rectangle 90°", "Rectangle 90°", "Rectangle 90°"],
        "crop": ["Обрезать", "Crop", "Recortar", "Rogner", "Zuschneiden", "Ritaglia", "Recortar", "裁剪", "切り抜き", "قص"],
        "crop.page": ["Настроить границы", "Adjust borders", "Ajustar bordes", "Ajuster les bords", "Ränder anpassen", "Regola bordi", "Ajustar bordas", "调整边框", "枠を調整", "ضبط الحدود"],
        "curve.book": ["Дуга (книга)", "Curve (book)", "Curva (libro)", "Courbe (livre)", "Bogen (Buch)", "Curva (libro)", "Curva (livro)", "曲线（书本）", "曲線（本）", "منحنى (كتاب)"],
        "delete": ["Удалить", "Delete", "Eliminar", "Supprimer", "Löschen", "Elimina", "Excluir", "删除", "削除", "حذف"],
        "delete.draft": ["Удалить черновик", "Delete draft", "Eliminar borrador", "Supprimer le brouillon", "Entwurf löschen", "Elimina bozza", "Excluir rascunho", "删除草稿", "下書きを削除", "حذف المسودة"],
        "delete.error": ["Не удалось удалить файл.", "Could not delete the file.", "No se pudo eliminar el archivo.", "Impossible de supprimer le fichier.", "Datei konnte nicht gelöscht werden.", "Impossibile eliminare il file.", "Não foi possível excluir o arquivo.", "无法删除文件。", "ファイルを削除できません。", "تعذّر حذف الملف."],
        "delete.pages": ["Удалить выбранные страницы?", "Delete selected pages?", "¿Eliminar las páginas elegidas?", "Supprimer les pages choisies ?", "Ausgewählte Seiten löschen?", "Eliminare le pagine scelte?", "Excluir as páginas selecionadas?", "删除所选页面？", "選択したページを削除しますか？", "حذف الصفحات المحددة؟"],
        "delete.selected": ["Удалить выбранные файлы (%@)?", "Delete selected files (%@)?", "¿Eliminar archivos (%@)?", "Supprimer les fichiers (%@) ?", "Dateien löschen (%@)?", "Eliminare i file (%@)?", "Excluir arquivos (%@)?", "删除所选文件（%@）？", "選択したファイル（%@）を削除しますか？", "حذف الملفات المحددة (%@)؟"],
        "document": ["Документ", "Document", "Documento", "Document", "Dokument", "Documento", "Documento", "文档", "書類", "مستند"],
        "done": ["Готово", "Done", "Listo", "Terminé", "Fertig", "Fine", "Concluído", "完成", "完了", "تم"],
        "duplicate": ["Дублировать", "Duplicate", "Duplicar", "Dupliquer", "Duplizieren", "Duplica", "Duplicar", "复制", "複製", "تكرار"],
        "exit.unsaved": ["Выйти без сохранения?", "Leave without saving?", "¿Salir sin guardar?", "Quitter sans enregistrer ?", "Ohne Speichern beenden?", "Uscire senza salvare?", "Sair sem salvar?", "不保存就退出？", "保存せずに終了しますか？", "الخروج دون حفظ؟"],
        "file.order": ["Порядок файлов", "File order", "Orden de archivos", "Ordre des fichiers", "Reihenfolge der Dateien", "Ordine dei file", "Ordem dos arquivos", "文件顺序", "ファイルの順序", "ترتيب الملفات"],
        "find": ["Поиск в PDF", "Find in PDF", "Buscar en PDF", "Chercher dans le PDF", "Im PDF suchen", "Cerca nel PDF", "Buscar no PDF", "在 PDF 中查找", "PDF内を検索", "بحث في PDF"],
        "find.button": ["Найти", "Find", "Buscar", "Chercher", "Suchen", "Cerca", "Buscar", "查找", "検索", "بحث"],
        "flash": ["Вспышка", "Flash", "Flash", "Flash", "Blitz", "Flash", "Flash", "闪光灯", "フラッシュ", "الفلاش"],
        "flash.auto": ["Авто", "Auto", "Auto", "Auto", "Auto", "Auto", "Auto", "自动", "自動", "تلقائي"],
        "flash.off": ["Выключена", "Off", "Apagado", "Désactivé", "Aus", "Spento", "Desligado", "关闭", "オフ", "إيقاف"],
        "flash.on": ["Включена", "On", "Encendido", "Activé", "Ein", "Acceso", "Ligado", "开启", "オン", "تشغيل"],
        "from.photos": ["Из фото", "From photos", "Desde fotos", "Depuis les photos", "Aus Fotos", "Dalle foto", "Das fotos", "从照片导入", "写真から", "من الصور"],
        "gray": ["Серый", "Gray", "Gris", "Gris", "Grau", "Grigio", "Cinza", "灰度", "グレー", "رمادي"],
        "home": ["Главная", "Home", "Inicio", "Accueil", "Start", "Home", "Início", "主页", "ホーム", "الرئيسية"],
        "keep.one.page": ["Последнюю страницу удалить нельзя.", "The last page cannot be deleted.", "No se puede eliminar la última página.", "Impossible de supprimer la dernière page.", "Die letzte Seite kann nicht gelöscht werden.", "Non puoi eliminare l’ultima pagina.", "Não é possível excluir a última página.", "无法删除最后一页。", "最後のページは削除できません。", "لا يمكن حذف الصفحة الأخيرة."],
        "language": ["Язык приложения", "App language", "Idioma", "Langue", "Sprache", "Lingua", "Idioma", "应用语言", "言語", "لغة التطبيق"],
        "language.note": ["По умолчанию русский. Доступно 10 языков.", "Russian by default. 10 languages available.", "Ruso por defecto. 10 idiomas.", "Russe par défaut. 10 langues.", "Standard ist Russisch. 10 Sprachen.", "Russo predefinito. 10 lingue.", "Russo por padrão. 10 idiomas.", "默认俄语，共 10 种语言。", "初期設定はロシア語。10言語対応。", "الروسية افتراضيًا. 10 لغات."],
        "leave.draft": ["Выйти, черновик оставить", "Leave and keep draft", "Salir y guardar borrador", "Quitter et garder le brouillon", "Beenden, Entwurf behalten", "Esci e tieni la bozza", "Sair e manter rascunho", "退出并保留草稿", "下書きを残して終了", "الخروج مع إبقاء المسودة"],
        "left": ["Слева", "Left", "Izquierda", "Gauche", "Links", "Sinistra", "Esquerda", "靠左", "左", "اليسار"],
        "lock.off": ["Выключить замок", "Turn lock off", "Quitar bloqueo", "Désactiver le verrou", "Sperre aus", "Disattiva blocco", "Desativar bloqueio", "关闭锁定", "ロックをオフ", "إيقاف القفل"],
        "lock.on": ["Включить замок", "Turn lock on", "Activar bloqueo", "Activer le verrou", "Sperre ein", "Attiva blocco", "Ativar bloqueio", "开启锁定", "ロックをオン", "تشغيل القفل"],
        "lock.unlock": ["Разблокировать", "Unlock", "Desbloquear", "Déverrouiller", "Entsperren", "Sblocca", "Desbloquear", "解锁", "ロック解除", "فتح القفل"],
        "merge": ["Объединить PDF", "Merge PDFs", "Unir PDF", "Fusionner des PDF", "PDFs zusammenführen", "Unisci PDF", "Juntar PDFs", "合并 PDF", "PDFを結合", "دمج PDF"],
        "merge.action": ["Объединить", "Merge", "Unir", "Fusionner", "Zusammenführen", "Unisci", "Juntar", "合并", "結合", "دمج"],
        "merge.error.message": ["Выберите минимум два исправных PDF.", "Choose at least two valid PDFs.", "Elige al menos dos PDF válidos.", "Choisissez au moins deux PDF valides.", "Mindestens zwei gültige PDFs wählen.", "Scegli almeno due PDF validi.", "Escolha ao menos dois PDFs válidos.", "请至少选择两个有效的 PDF。", "有効なPDFを2つ以上選んでください。", "اختر ملفي PDF صالحين على الأقل."],
        "merge.error.title": ["Не удалось объединить PDF", "Could not merge PDFs", "No se pudieron unir los PDF", "Échec de la fusion", "Zusammenführen fehlgeschlagen", "Unione non riuscita", "Falha ao juntar", "合并失败", "結合できませんでした", "تعذّر الدمج"],
        "merge.pick.failed": ["Не удалось выбрать файлы.", "Could not pick the files.", "No se pudieron elegir los archivos.", "Impossible de choisir les fichiers.", "Dateiauswahl fehlgeschlagen.", "Selezione non riuscita.", "Falha ao escolher arquivos.", "无法选择文件。", "ファイルを選択できません。", "تعذّر اختيار الملفات."],
        "merge.progress": ["Объединяю PDF…", "Merging…", "Uniendo…", "Fusion…", "Wird zusammengeführt…", "Unione…", "Juntando…", "正在合并…", "結合中…", "جارٍ الدمج…"],
        "mode": ["Режим", "Mode", "Modo", "Mode", "Modus", "Modalità", "Modo", "模式", "モード", "الوضع"],
        "move": ["Порядок", "Reorder", "Ordenar", "Réorganiser", "Anordnen", "Riordina", "Reordenar", "排序", "並べ替え", "ترتيب"],
        "name.placeholder": ["Название", "Name", "Nombre", "Nom", "Name", "Nome", "Nome", "名称", "名前", "الاسم"],
        "no.results": ["Ничего не найдено", "No results", "Sin resultados", "Aucun résultat", "Keine Treffer", "Nessun risultato", "Nada encontrado", "无结果", "結果なし", "لا توجد نتائج"],
        "open": ["Открыть", "Open", "Abrir", "Ouvrir", "Öffnen", "Apri", "Abrir", "打开", "開く", "فتح"],
        "clean.page": ["Очистка", "Cleanup", "Limpiar", "Nettoyer", "Bereinigen", "Pulisci", "Limpar", "清理", "クリーンアップ", "تنظيف"],
        "qr.scan": ["QR-коды", "QR codes", "Códigos QR", "Codes QR", "QR-Codes", "Codici QR", "Códigos QR", "二维码", "QRコード", "رموز QR"],
        "qr.none": ["QR-коды не найдены на текущей странице.", "No QR codes found on this page.", "No se encontraron códigos QR.", "Aucun code QR trouvé.", "Keine QR-Codes gefunden.", "Nessun codice QR trovato.", "Nenhum código QR encontrado.", "当前页未找到二维码。", "このページにQRコードがありません。", "لم يتم العثور على رموز QR."],
        "qr.fail": ["Не удалось распознать QR-коды.", "Could not read QR codes.", "No se pudieron leer los códigos QR.", "Impossible de lire les codes QR.", "QR-Codes konnten nicht gelesen werden.", "Impossibile leggere i codici QR.", "Não foi possível ler os códigos QR.", "无法读取二维码。", "QRコードを読み取れませんでした。", "تعذّرت قراءة رموز QR."],
        "book.spread": ["Разворот книги: две страницы", "Book spread: two pages", "Libro: dos páginas", "Livre : deux pages", "Buch: zwei Seiten", "Libro: due pagine", "Livro: duas páginas", "书籍：双页", "本：見開き2ページ", "كتاب: صفحتان"],
        "book.spread.note": ["В режиме «Книга» снимайте весь разворот, расположив корешок вертикально по центру. Границы каждой страницы можно исправить.", "In Book mode, capture the entire spread with the spine vertical and centered. Adjust each page’s borders afterward.", "En modo Libro, centra el lomo verticalmente y ajusta los bordes después.", "En mode Livre, centrez la reliure verticalement puis ajustez les bords.", "Im Buchmodus den Falz vertikal zentrieren; Ränder danach anpassen.", "In modalità Libro, centra il dorso in verticale e regola i bordi.", "No modo Livro, centralize a lombada na vertical e ajuste as bordas.", "书籍模式下将书脊垂直居中拍摄，之后可调整每页边缘。", "本モードで背を縦に中央へ配置し、撮影後に各ページの枠を調整します。", "في وضع الكتاب اجعل الكعب عمودياً في الوسط ثم اضبط حدود الصفحتين."],
        "clean.adaptive": ["Подбирать цвет бумаги", "Match paper color", "Igualar color del papel", "Adapter la couleur du papier", "Papierfarbe anpassen", "Adatta colore carta", "Combinar cor do papel", "匹配纸张颜色", "用紙の色に合わせる", "مطابقة لون الورق"],
        "clean.brush": ["Кисть", "Brush", "Pincel", "Pinceau", "Pinsel", "Pennello", "Pincel", "画笔", "ブラシ", "فرشاة"],
        "clean.undo": ["Отменить", "Undo", "Deshacer", "Annuler", "Rückgängig", "Annulla", "Desfazer", "撤销", "元に戻す", "تراجع"],
        "adjust.image": ["Настроить", "Adjust", "Ajustar", "Ajuster", "Anpassen", "Regola", "Ajustar", "调整", "調整", "ضبط"],
        "adjust.brightness": ["Яркость", "Brightness", "Brillo", "Luminosité", "Helligkeit", "Luminosità", "Brilho", "亮度", "明るさ", "السطوع"],
        "adjust.contrast": ["Контраст", "Contrast", "Contraste", "Contraste", "Kontrast", "Contrasto", "Contraste", "对比度", "コントラスト", "التباين"],
        "adjust.reset": ["Сбросить", "Reset", "Restablecer", "Réinitialiser", "Zurücksetzen", "Ripristina", "Redefinir", "重置", "リセット", "إعادة ضبط"],
        "original": ["Оригинал", "Original", "Original", "Original", "Original", "Originale", "Original", "原图", "オリジナル", "الأصل"],
        "page": ["Страница", "Page", "Página", "Page", "Seite", "Pagina", "Página", "页", "ページ", "صفحة"],
        "page.count": ["Страница %d", "Page %d", "Página %d", "Page %d", "Seite %d", "Pagina %d", "Página %d", "第 %d 页", "%dページ", "صفحة %d"],
        "page.hidden": ["Скрыть ленту страниц", "Hide page strip", "Ocultar páginas", "Masquer les pages", "Seitenleiste ausblenden", "Nascondi pagine", "Ocultar páginas", "隐藏页面栏", "ページ一覧を隠す", "إخفاء الصفحات"],
        "page.number": ["Страница %d", "Page %d", "Página %d", "Page %d", "Seite %d", "Pagina %d", "Página %d", "第 %d 页", "%dページ", "صفحة %d"],
        "page.of": ["Страница %@ из %@", "Page %@ of %@", "Página %@ de %@", "Page %@ sur %@", "Seite %@ von %@", "Pagina %@ di %@", "Página %@ de %@", "第 %@ 页，共 %@ 页", "%@ / %@ ページ", "صفحة %@ من %@"],
        "page.order": ["Порядок страниц", "Page order", "Orden de páginas", "Ordre des pages", "Seitenreihenfolge", "Ordine pagine", "Ordem das páginas", "页面顺序", "ページの順序", "ترتيب الصفحات"],
        "page.shown": ["Показать ленту страниц", "Show page strip", "Mostrar páginas", "Afficher les pages", "Seitenleiste zeigen", "Mostra pagine", "Mostrar páginas", "显示页面栏", "ページ一覧を表示", "إظهار الصفحات"],
        "photo.error.title": ["Часть фото не обработана", "Some photos failed", "Algunas fotos fallaron", "Certaines photos ont échoué", "Einige Fotos fehlgeschlagen", "Alcune foto non elaborate", "Algumas fotos falharam", "部分照片处理失败", "一部の写真を処理できません", "تعذّرت معالجة بعض الصور"],
        "read.docs": ["Читаю документы…", "Reading documents…", "Leyendo…", "Lecture…", "Dokumente werden gelesen…", "Lettura…", "Lendo…", "正在读取…", "読み込み中…", "جارٍ القراءة…"],
        "recognize": ["Распознать текст", "Recognize text", "Reconocer texto", "Reconnaître le texte", "Text erkennen", "Riconosci testo", "Reconhecer texto", "识别文字", "文字認識", "التعرّف على النص"],
        "remove.curve": ["Убрать изгиб рамки", "Remove curve", "Quitar curva", "Supprimer la courbe", "Bogen entfernen", "Rimuovi curva", "Remover curva", "移除曲线", "曲線を解除", "إزالة الانحناء"],
        "rename": ["Переименовать", "Rename", "Renombrar", "Renommer", "Umbenennen", "Rinomina", "Renomear", "重命名", "名前を変更", "إعادة تسمية"],
        "rename.document": ["Переименовать документ", "Rename document", "Renombrar documento", "Renommer le document", "Dokument umbenennen", "Rinomina documento", "Renomear documento", "重命名文档", "書類名を変更", "إعادة تسمية المستند"],
        "retake": ["Переснять", "Retake", "Repetir", "Reprendre", "Neu aufnehmen", "Rifai", "Refazer", "重拍", "撮り直す", "إعادة التصوير"],
        "right": ["Справа", "Right", "Derecha", "Droite", "Rechts", "Destra", "Direita", "靠右", "右", "اليمين"],
        "rotate.left": ["Повернуть влево", "Rotate left", "Girar a la izquierda", "Tourner à gauche", "Nach links drehen", "Ruota a sinistra", "Girar à esquerda", "向左旋转", "左に回転", "تدوير لليسار"],
        "rotate": ["Повернуть", "Rotate", "Girar", "Pivoter", "Drehen", "Ruota", "Girar", "旋转", "回転", "تدوير"],
        "save": ["Сохранить", "Save", "Guardar", "Enregistrer", "Speichern", "Salva", "Salvar", "保存", "保存", "حفظ"],
        "save.changes.failed": ["Не получилось сохранить изменения", "Could not save changes", "No se guardaron los cambios", "Modifications non enregistrées", "Änderungen nicht gespeichert", "Modifiche non salvate", "Alterações não salvas", "无法保存更改", "変更を保存できません", "تعذّر حفظ التغييرات"],
        "save.failed": ["Не получилось сохранить PDF", "Could not save PDF", "No se pudo guardar el PDF", "Échec de l’enregistrement", "PDF nicht gespeichert", "PDF non salvato", "Falha ao salvar PDF", "无法保存 PDF", "PDFを保存できません", "تعذّر حفظ PDF"],
        "review.save": ["Просмотр", "Review", "Revisar", "Aperçu", "Prüfen", "Rivedi", "Revisar", "预览", "確認", "مراجعة"],
        "save.pdf": ["Сохранить PDF", "Save PDF", "Guardar PDF", "Enregistrer PDF", "PDF speichern", "Salva PDF", "Salvar PDF", "保存 PDF", "PDFを保存", "حفظ PDF"],
        "scan": ["Скан", "Scan", "Escanear", "Scanner", "Scannen", "Scansiona", "Digitalizar", "扫描", "スキャン", "مسح"],
        "search": ["Название или текст", "Name or text", "Nombre o texto", "Nom ou texte", "Name oder Text", "Nome o testo", "Nome ou texto", "名称或文字", "名前または本文", "الاسم أو النص"],
        "search.empty": ["Введите слово для поиска", "Enter a word to search", "Escribe una palabra", "Saisissez un mot", "Suchwort eingeben", "Scrivi una parola", "Digite uma palavra", "输入要查找的词", "検索語を入力", "اكتب كلمة للبحث"],
        "search.progress": ["Ищу…", "Searching…", "Buscando…", "Recherche…", "Suche…", "Ricerca…", "Buscando…", "正在查找…", "検索中…", "جارٍ البحث…"],
        "search.try": ["Попробуйте другое слово", "Try another word", "Prueba otra palabra", "Essayez un autre mot", "Anderes Wort versuchen", "Prova un’altra parola", "Tente outra palavra", "换个词试试", "別の語で試してください", "جرّب كلمة أخرى"],
        "select.all": ["Выбрать всё", "Select all", "Seleccionar todo", "Tout choisir", "Alle auswählen", "Seleziona tutto", "Selecionar tudo", "全选", "すべて選択", "تحديد الكل"],
        "select.none": ["Снять всё", "Deselect all", "Quitar selección", "Tout désélectionner", "Auswahl aufheben", "Deseleziona", "Limpar seleção", "取消全选", "選択解除", "إلغاء التحديد"],
        "selected.count": ["Выбрано: %d", "Selected: %d", "Elegidas: %d", "Sélection : %d", "Ausgewählt: %d", "Selezionate: %d", "Selecionadas: %d", "已选：%d", "選択：%d", "المحدد: %d"],
        "selected.pages.message": ["Будет удалено страниц: %d", "Pages to delete: %d", "Páginas a eliminar: %d", "Pages à supprimer : %d", "Zu löschende Seiten: %d", "Pagine da eliminare: %d", "Páginas a excluir: %d", "将删除页数：%d", "削除するページ数：%d", "صفحات للحذف: %d"],
        "settings": ["Настройки", "Settings", "Ajustes", "Réglages", "Einstellungen", "Impostazioni", "Ajustes", "设置", "設定", "الإعدادات"],
        "share": ["Отправить", "Share", "Enviar", "Envoyer", "Teilen", "Condividi", "Enviar", "分享", "共有", "مشاركة"],
        "share.action": ["Поделиться", "Share", "Compartir", "Partager", "Teilen", "Condividi", "Compartilhar", "分享", "共有", "مشاركة"],
        "sides": ["Стороны", "Sides", "Lados", "Côtés", "Seiten", "Lati", "Lados", "边线", "辺", "الأضلاع"],
        "signature": ["Подписать", "Sign", "Firmar", "Signer", "Unterschreiben", "Firma", "Assinar", "签名", "署名", "توقيع"],
        "signature.clear": ["Стереть", "Clear", "Borrar", "Effacer", "Löschen", "Cancella", "Limpar", "清除", "消去", "مسح"],
        "signature.place": ["Поставить", "Place", "Colocar", "Placer", "Einfügen", "Inserisci", "Inserir", "放置", "配置", "وضع"],
        "signature.position": ["Где поставить", "Position", "Posición", "Position", "Position", "Posizione", "Posição", "位置", "位置", "الموضع"],
        "signature.title": ["Подпись внизу страницы", "Signature at page bottom", "Firma al pie", "Signature en bas de page", "Unterschrift unten", "Firma in basso", "Assinatura no rodapé", "页面底部签名", "ページ下部に署名", "توقيع أسفل الصفحة"],
        "split": ["Страницу отдельно", "Extract page", "Extraer página", "Extraire la page", "Seite extrahieren", "Estrai pagina", "Extrair página", "提取页面", "ページを抽出", "استخراج الصفحة"],
        "export": ["Экспорт", "Export", "Exportar", "Exporter", "Exportieren", "Esporta", "Exportar", "导出", "書き出し", "تصدير"],
        "straight": ["Прямые", "Straight", "Rectos", "Droits", "Gerade", "Dritti", "Retos", "直线", "直線", "مستقيمة"],
        "system.language": ["Язык iPhone", "iPhone language", "Idioma del iPhone", "Langue de l’iPhone", "iPhone-Sprache", "Lingua di iPhone", "Idioma do iPhone", "iPhone 语言", "iPhoneの言語", "لغة iPhone"],
        "text.layer": ["Выделяемый текст в PDF (медленнее)", "Selectable text in PDF (slower)", "Texto seleccionable (más lento)", "Texte sélectionnable (plus lent)", "Markierbarer Text (langsamer)", "Testo selezionabile (più lento)", "Texto selecionável (mais lento)", "PDF 可选文字（较慢）", "選択可能な文字（低速）", "نص قابل للتحديد (أبطأ)"],
        "working": ["Обрабатываю…", "Processing…", "Procesando…", "Traitement…", "Wird verarbeitet…", "Elaborazione…", "Processando…", "处理中…", "処理中…", "جارٍ المعالجة…"],
        "zoom": ["Зум", "Zoom", "Zoom", "Zoom", "Zoom", "Zoom", "Zoom", "变焦", "ズーム", "تكبير"],
        "f.scan": ["Скан", "Scan", "Escaneo", "Scan", "Scan", "Scansione", "Digitalização", "扫描", "スキャン", "مسح"],
        "f.merged": ["Объединённый PDF", "Merged PDF", "PDF unido", "PDF fusionné", "Zusammengeführt", "PDF unito", "PDF unido", "合并的 PDF", "結合PDF", "PDF مدمج"],
        "f.compressed": ["сжатый", "compressed", "comprimido", "compressé", "komprimiert", "compresso", "compactado", "压缩", "圧縮", "مضغوط"],
        "saving": ["Сохраняю…", "Saving…", "Guardando…", "Enregistrement…", "Speichern…", "Salvataggio…", "Salvando…", "正在保存…", "保存中…", "جارٍ الحفظ…"],
        "progress": ["Страница %d из %d", "Page %d of %d", "Página %d de %d", "Page %d sur %d", "Seite %d von %d", "Pagina %d di %d", "Página %d de %d", "第 %d 页，共 %d 页", "%d / %d ページ", "صفحة %d من %d"],
        "delete.doc": ["Удалить документ?", "Delete document?", "¿Eliminar documento?", "Supprimer le document ?", "Dokument löschen?", "Eliminare il documento?", "Excluir documento?", "删除文档？", "書類を削除しますか？", "حذف المستند؟"],
        "delete.page": ["Удалить страницу?", "Delete page?", "¿Eliminar página?", "Supprimer la page ?", "Seite löschen?", "Eliminare la pagina?", "Excluir página?", "删除页面？", "ページを削除しますか？", "حذف الصفحة؟"],
        "faceid.key": ["Добавь в Info.plist ключ NSFaceIDUsageDescription.", "Add NSFaceIDUsageDescription to Info.plist.", "Añade NSFaceIDUsageDescription a Info.plist.", "Ajoutez NSFaceIDUsageDescription à Info.plist.", "NSFaceIDUsageDescription in Info.plist ergänzen.", "Aggiungi NSFaceIDUsageDescription a Info.plist.", "Adicione NSFaceIDUsageDescription ao Info.plist.", "请在 Info.plist 中添加 NSFaceIDUsageDescription。", "Info.plistにNSFaceIDUsageDescriptionを追加してください。", "أضف NSFaceIDUsageDescription إلى Info.plist."],
        "delete.n": ["Удалить (%d)", "Delete (%d)", "Eliminar (%d)", "Supprimer (%d)", "Löschen (%d)", "Elimina (%d)", "Excluir (%d)", "删除（%d）", "削除（%d）", "حذف (%d)"],
        "delete.fail.n": ["Не удалось удалить файлов: %d", "Files not deleted: %d", "Archivos no eliminados: %d", "Fichiers non supprimés : %d", "Nicht gelöscht: %d", "File non eliminati: %d", "Arquivos não excluídos: %d", "未删除文件数：%d", "削除できないファイル：%d", "ملفات لم تُحذف: %d"],
        "name.dot": ["Название не может начинаться с точки.", "A name cannot start with a dot.", "El nombre no puede empezar con punto.", "Le nom ne peut pas commencer par un point.", "Name darf nicht mit Punkt beginnen.", "Il nome non può iniziare con un punto.", "O nome não pode começar com ponto.", "名称不能以点开头。", "名前は「.」で始められません。", "لا يمكن أن يبدأ الاسم بنقطة."],
        "rename.fail": ["Не получилось переименовать. Возможно, название занято.", "Rename failed. The name may be taken.", "No se pudo renombrar; quizá ya existe.", "Échec : ce nom existe peut-être déjà.", "Umbenennen fehlgeschlagen, Name evtl. vergeben.", "Rinomina fallita: nome forse in uso.", "Falha ao renomear; o nome pode existir.", "重命名失败，名称可能已存在。", "変更できません。同名があるかもしれません。", "تعذّرت إعادة التسمية؛ قد يكون الاسم مستخدمًا."],
        "name.invalid": ["Введите корректное название.", "Enter a valid name.", "Escribe un nombre válido.", "Saisissez un nom valide.", "Gültigen Namen eingeben.", "Inserisci un nome valido.", "Digite um nome válido.", "请输入有效名称。", "正しい名前を入力してください。", "أدخل اسمًا صالحًا."],
        "name.exists": ["Файл с таким названием уже есть.", "A file with this name exists.", "Ya existe un archivo con ese nombre.", "Un fichier porte déjà ce nom.", "Datei mit diesem Namen existiert.", "Esiste già un file con questo nome.", "Já existe um arquivo com esse nome.", "同名文件已存在。", "同名のファイルがあります。", "يوجد ملف بهذا الاسم."],
        "renamed": ["Документ переименован.", "Document renamed.", "Documento renombrado.", "Document renommé.", "Dokument umbenannt.", "Documento rinominato.", "Documento renomeado.", "文档已重命名。", "名前を変更しました。", "تمت إعادة التسمية."],
        "add.fail.n": ["Не удалось добавить фото: %d", "Photos not added: %d", "Fotos no añadidas: %d", "Photos non ajoutées : %d", "Nicht hinzugefügt: %d", "Foto non aggiunte: %d", "Fotos não adicionadas: %d", "未添加照片数：%d", "追加できない写真：%d", "صور لم تُضف: %d"],
        "ocr.partial": ["⚠️ Не распознано страниц: %d", "⚠️ Pages not recognized: %d", "⚠️ Páginas sin reconocer: %d", "⚠️ Pages non reconnues : %d", "⚠️ Nicht erkannt: %d", "⚠️ Pagine non riconosciute: %d", "⚠️ Páginas não reconhecidas: %d", "⚠️ 未识别页数：%d", "⚠️ 認識できないページ：%d", "⚠️ صفحات لم تُقرأ: %d"],
        "ocr.fail": ["Не получилось распознать текст.", "Text recognition failed.", "No se pudo reconocer el texto.", "Échec de la reconnaissance.", "Texterkennung fehlgeschlagen.", "Riconoscimento non riuscito.", "Falha no reconhecimento.", "文字识别失败。", "文字を認識できません。", "تعذّر التعرّف على النص."],
        "folder.all": ["Все папки", "All folders", "Todas las carpetas", "Tous les dossiers", "Alle Ordner", "Tutte le cartelle", "Todas as pastas", "所有文件夹", "すべてのフォルダ", "كل المجلدات"],
        "folder.none": ["Без папки", "No folder", "Sin carpeta", "Sans dossier", "Ohne Ordner", "Nessuna cartella", "Sem pasta", "无文件夹", "フォルダなし", "بلا مجلد"],
        "folder.new": ["Создать папку", "New folder", "Nueva carpeta", "Nouveau dossier", "Neuer Ordner", "Nuova cartella", "Nova pasta", "新建文件夹", "新規フォルダ", "مجلد جديد"],
        "folder.move": ["Переместить в папку", "Move to folder", "Mover a carpeta", "Déplacer vers un dossier", "In Ordner verschieben", "Sposta nella cartella", "Mover para pasta", "移至文件夹", "フォルダに移動", "نقل إلى مجلد"],
        "folder.remove": ["Удалить папку", "Remove folder", "Eliminar carpeta", "Supprimer le dossier", "Ordner löschen", "Elimina cartella", "Excluir pasta", "删除文件夹", "フォルダを削除", "حذف المجلد"],
        "folder.remove.note": ["Документы останутся в библиотеке без папки.", "Documents will remain in the library without a folder.", "Los documentos permanecerán en la biblioteca.", "Les documents restent dans la bibliothèque.", "Dokumente bleiben in der Bibliothek.", "I documenti restano nella raccolta.", "Os documentos permanecem na biblioteca.", "文档将保留在资料库中。", "書類はライブラリに残ります。", "تبقى المستندات في المكتبة."],
        "library.auto.name": ["Автоназвание по тексту PDF", "Name scans from PDF text", "Nombrar escaneos por texto", "Nommer les scans selon le texte", "Scans nach PDF-Text benennen", "Nomina scansioni dal testo", "Nomear digitalizações pelo texto", "根据 PDF 文本命名", "PDFテキストで自動命名", "تسمية المسح حسب النص"],
        "library.auto.name.note": ["Использует первую подходящую строку распознанного текста в имени файла. Может включать личные данные.", "Uses the first suitable recognized line in the filename. May include personal data.", "Usa una línea reconocida en el nombre; puede incluir datos personales.", "Utilise une ligne reconnue dans le nom ; peut contenir des données personnelles.", "Nutzt eine erkannte Textzeile; kann persönliche Daten enthalten.", "Usa una riga riconosciuta; può includere dati personali.", "Usa uma linha reconhecida; pode incluir dados pessoais.", "使用识别出的文本行命名，可能包含个人信息。", "認識した行をファイル名に使用します。個人情報を含む場合があります。", "يستخدم سطراً من النص وقد يتضمن بيانات شخصية."],
        "pdf.protect": ["Защитить PDF паролем", "Password-protect PDF", "Proteger PDF con contraseña", "Protéger le PDF par mot de passe", "PDF mit Passwort schützen", "Proteggi PDF con password", "Proteger PDF com senha", "PDF 密码保护", "PDFをパスワード保護", "حماية PDF بكلمة مرور"],
        "pdf.password": ["Пароль", "Password", "Contraseña", "Mot de passe", "Passwort", "Password", "Senha", "密码", "パスワード", "كلمة المرور"],
        "pdf.confirm.password": ["Повторите пароль", "Confirm password", "Confirmar contraseña", "Confirmer le mot de passe", "Passwort bestätigen", "Conferma password", "Confirmar senha", "确认密码", "パスワードを確認", "تأكيد كلمة المرور"],
        "pdf.protect.note": ["Будет создана отдельная защищённая копия. Оригинал не изменится. Сохраните пароль: приложение его не хранит.", "A separate protected copy will be created. The original is unchanged. Keep your password; the app does not store it.", "Se creará una copia protegida. El original no cambia. Guarda la contraseña.", "Une copie protégée sera créée. L’original reste intact. Conservez le mot de passe.", "Eine geschützte Kopie wird erstellt. Das Original bleibt unverändert. Passwort aufbewahren.", "Verrà creata una copia protetta. L’originale resta intatto. Conserva la password.", "Uma cópia protegida será criada. O original não muda. Guarde a senha.", "将创建受保护的副本，原件不变。请保管密码。", "保護されたコピーを作成します。原本は変更されません。パスワードは保管してください。", "سيتم إنشاء نسخة محمية دون تغيير الأصل. احتفظ بكلمة المرور."],
        "pdf.protect.fail": ["Не удалось создать или сохранить защищённую копию.", "Could not create or save the protected copy.", "No se pudo crear o guardar la copia protegida.", "Impossible de créer ou enregistrer la copie protégée.", "Geschützte Kopie konnte nicht erstellt oder gespeichert werden.", "Impossibile creare o salvare la copia protetta.", "Não foi possível criar ou salvar a cópia protegida.", "无法创建或保存受保护的副本。", "保護されたコピーを作成または保存できませんでした。", "تعذّر إنشاء النسخة المحمية أو حفظها."],
        "ocr.edit.note": ["Исправления сохраняются только при экспорте текста; исходный PDF не меняется.", "Edits apply to the exported text only; the original PDF is unchanged.", "Los cambios solo afectan al texto exportado; el PDF original no cambia.", "Les modifications concernent uniquement le texte exporté ; le PDF original reste intact.", "Änderungen gelten nur für den Textexport; das Original-PDF bleibt unverändert.", "Le modifiche riguardano solo il testo esportato; il PDF originale resta invariato.", "As alterações afetam apenas o texto exportado; o PDF original não muda.", "修改仅应用于导出的文本，原始 PDF 不变。", "編集は書き出すテキストにのみ反映され、元のPDFは変更されません。", "تُطبّق التعديلات على النص المصدّر فقط ولا يتغيّر ملف PDF الأصلي."],
        "ocr.export.txt": ["Сохранить TXT", "Save TXT", "Guardar TXT", "Enregistrer TXT", "TXT speichern", "Salva TXT", "Salvar TXT", "保存 TXT", "TXTを保存", "حفظ TXT"],
        "ocr.export.fail": ["Не удалось сохранить текст.", "Could not save text.", "No se pudo guardar el texto.", "Impossible d’enregistrer le texte.", "Text konnte nicht gespeichert werden.", "Impossibile salvare il testo.", "Não foi possível salvar o texto.", "无法保存文本。", "テキストを保存できません。", "تعذّر حفظ النص."],
        "ocr.none": ["Текст не найден.", "No text found.", "No se encontró texto.", "Aucun texte trouvé.", "Kein Text gefunden.", "Nessun testo trovato.", "Nenhum texto encontrado.", "未找到文字。", "文字がありません。", "لم يُعثر على نص."],
        "pick.two": ["Выберите минимум два PDF.", "Choose at least two PDFs.", "Elige al menos dos PDF.", "Choisissez au moins deux PDF.", "Mindestens zwei PDFs wählen.", "Scegli almeno due PDF.", "Escolha ao menos dois PDFs.", "请至少选择两个 PDF。", "PDFを2つ以上選んでください。", "اختر ملفين على الأقل."],
        "merged.ok": ["Объединённый PDF сохранён: %@", "Merged PDF saved: %@", "PDF unido guardado: %@", "PDF fusionné enregistré : %@", "Gespeichert: %@", "PDF unito salvato: %@", "PDF unido salvo: %@", "已保存：%@", "保存しました：%@", "تم الحفظ: %@"],
        "page.saved": ["Страница сохранена: %@", "Page saved: %@", "Página guardada: %@", "Page enregistrée : %@", "Seite gespeichert: %@", "Pagina salvata: %@", "Página salva: %@", "页面已保存：%@", "ページを保存：%@", "حُفظت الصفحة: %@"],
        "search.clear": ["Очистить поиск", "Clear search", "Borrar búsqueda", "Effacer la recherche", "Suche löschen", "Cancella ricerca", "Limpar busca", "清除搜索", "検索を消去", "مسح البحث"],
        "compress.fail": ["Не получилось сжать PDF.", "Could not compress PDF.", "No se pudo comprimir.", "Échec de la compression.", "Komprimieren fehlgeschlagen.", "Compressione non riuscita.", "Falha ao compactar.", "无法压缩。", "圧縮できません。", "تعذّر الضغط."],
        "compress.small": ["Файл уже компактный.", "The file is already small.", "El archivo ya es pequeño.", "Le fichier est déjà compact.", "Datei ist bereits klein.", "Il file è già compatto.", "O arquivo já é pequeno.", "文件已经很小。", "すでに十分小さいです。", "الملف صغير بالفعل."],
        "compress.ok": ["Готово: было %@, стало %@.", "Done: %@ → %@.", "Listo: %@ → %@.", "Terminé : %@ → %@.", "Fertig: %@ → %@.", "Fatto: %@ → %@.", "Pronto: %@ → %@.", "完成：%@ → %@。", "完了：%@ → %@。", "تم: %@ ← %@."],
        "pages.drag.hint": ["Удерживай лист: перетащи для порядка или в корзину", "Hold a page: move to reorder or drop in the bin", "Mantén una página: muévela o arrástrala a la papelera", "Maintenez une page pour la déplacer ou la supprimer", "Seite halten: verschieben oder in den Papierkorb ziehen", "Tieni premuta una pagina: sposta o trascina nel cestino", "Segure a página para mover ou arrastar à lixeira", "长按页面以排序或拖入废纸篓", "ページを長押しして並べ替え・ゴミ箱へ移動", "اضغط مطولًا لترتيب الصفحة أو سحبها إلى السلة"],
        "pages.move.before": ["На одну страницу раньше", "Move one page earlier", "Mover una página antes", "Déplacer avant", "Eine Seite nach vorne", "Sposta una pagina prima", "Mover uma página antes", "前移一页", "1ページ前へ", "نقل صفحة للخلف"],
        "pages.move.after": ["На одну страницу позже", "Move one page later", "Mover una página después", "Déplacer après", "Eine Seite nach hinten", "Sposta una pagina dopo", "Mover uma página depois", "后移一页", "1ページ後へ", "نقل صفحة للأمام"],
        "focal.current": ["Основная камера, эквивалент %d мм", "Main camera, %d mm equivalent", "Cámara principal, equivalente a %d mm", "Caméra principale, équivalent %d mm", "Hauptkamera, %d mm äquivalent", "Fotocamera principale, equivalente %d mm", "Câmera principal, equivalente a %d mm", "主摄，等效 %d 毫米", "メインカメラ、%d mm相当", "الكاميرا الرئيسية، ما يعادل %d مم"],
        "focal.hint": ["Нажми для переключения 24, 28 и 35 мм", "Tap to cycle 24, 28 and 35 mm", "Toca para alternar 24, 28 y 35 mm", "Touchez pour alterner 24, 28 et 35 mm", "Tippen für 24, 28 und 35 mm", "Tocca per alternare 24, 28 e 35 mm", "Toque para alternar 24, 28 e 35 mm", "轻点切换 24、28 和 35 毫米", "タップして24・28・35 mmを切り替え", "اضغط للتبديل بين 24 و28 و35 مم"],
        "yes": ["Да", "Yes", "Sí", "Oui", "Ja", "Sì", "Sim", "是", "はい", "نعم"],
        "delete.page.center": ["Удалить эту страницу?", "Delete this page?", "¿Eliminar esta página?", "Supprimer cette page ?", "Diese Seite löschen?", "Eliminare questa pagina?", "Excluir esta página?", "删除此页面？", "このページを削除しますか？", "حذف هذه الصفحة؟"],
        "delete.file.center": ["Удалить этот файл?", "Delete this file?", "¿Eliminar este archivo?", "Supprimer ce fichier ?", "Diese Datei löschen?", "Eliminare questo file?", "Excluir este arquivo?", "删除此文件？", "このファイルを削除しますか？", "حذف هذا الملف؟"],
        "delete.draft.center": ["Удалить все снятые страницы?", "Delete all captured pages?", "¿Eliminar todas las páginas capturadas?", "Supprimer toutes les pages capturées ?", "Alle aufgenommenen Seiten löschen?", "Eliminare tutte le pagine acquisite?", "Excluir todas as páginas capturadas?", "删除所有已拍摄页面？", "撮影したページをすべて削除しますか？", "حذف جميع الصفحات الملتقطة؟"],
        "scan.batch": ["Серия", "Batch", "Lote", "Série", "Stapel", "Serie", "Lote", "连续扫描", "連続スキャン", "دفعة"],
        "scan.single": ["По одной", "Single", "Una página", "Une page", "Einzeln", "Singola", "Uma página", "单页", "単ページ", "صفحة واحدة"],
        "scan.receipt": ["Чек", "Receipt", "Recibo", "Reçu", "Beleg", "Ricevuta", "Recibo", "收据", "領収書", "إيصال"],
        "scan.card": ["Визитка", "Business card", "Tarjeta", "Carte de visite", "Visitenkarte", "Biglietto", "Cartão", "名片", "名刺", "بطاقة عمل"],
        "id.pair.title": ["Две стороны удостоверения", "Two sides of ID", "Dos lados de identificación", "Recto verso de la pièce", "Zwei Ausweisseiten", "Due lati del documento", "Dois lados do documento", "证件正反面", "身分証の両面", "وجها الهوية"],
        "id.pair.one": ["На одном листе A4", "On one A4 sheet", "En una hoja A4", "Sur une feuille A4", "Auf einem A4-Blatt", "Su un foglio A4", "Em uma folha A4", "合并到一张 A4", "A4一枚にまとめる", "على ورقة A4 واحدة"],
        "id.pair.separate": ["На отдельных страницах", "On separate pages", "En páginas separadas", "Sur des pages séparées", "Auf getrennten Seiten", "Su pagine separate", "Em páginas separadas", "分别保存两页", "別々のページ", "في صفحات منفصلة"],
        "id.pair.note": ["Первая сторона сверху, вторая снизу. Обе сохраняются без растягивания. Проверьте порядок страниц.", "First side above, second below. Both keep their proportions. Check page order.", "Primera cara arriba, segunda abajo, sin deformación.", "Première face en haut, seconde en bas, sans déformation.", "Erste Seite oben, zweite unten, ohne Verzerrung.", "Primo lato sopra, secondo sotto, senza deformazioni.", "Primeiro lado acima, segundo abaixo, sem distorção.", "第一面在上，第二面在下，保持比例。", "上に表面、下に裏面。縦横比を維持します。", "الوجه الأول أعلى والثاني أسفل مع الحفاظ على النسب."],
        "scan.id": ["Удостоверение", "ID card", "Identificación", "Identité", "Ausweis", "Identità", "Identidade", "证件", "身分証", "هوية"],
        "scan.board": ["Доска", "Whiteboard", "Pizarra", "Tableau", "Whiteboard", "Lavagna", "Quadro", "白板", "ホワイトボード", "سبورة"],
        "library.all": ["Все", "All", "Todos", "Tous", "Alle", "Tutti", "Todos", "全部", "すべて", "الكل"],
        "library.recent": ["Недавние", "Recent", "Recientes", "Récents", "Zuletzt", "Recenti", "Recentes", "最近", "最近", "الأخيرة"],
        "library.favorites": ["Избранное", "Favorites", "Favoritos", "Favoris", "Favoriten", "Preferiti", "Favoritos", "收藏", "お気に入り", "المفضلة"],
        "library.empty": ["Нет документов", "No documents", "Sin documentos", "Aucun document", "Keine Dokumente", "Nessun documento", "Sem documentos", "无文档", "書類なし", "لا مستندات"],
        "scan.hq": ["Высококачественное сканирование", "High-quality scanning", "Escaneo de alta calidad", "Numérisation haute qualité", "Hochwertiger Scan", "Scansione di alta qualità", "Digitalização de alta qualidade", "高质量扫描", "高画質スキャン", "مسح ضوئي عالي الجودة"],
        "scan.mode": ["Режим сканирования", "Scan mode", "Modo de escaneo", "Mode de numérisation", "Scanmodus", "Modalità scansione", "Modo de digitalização", "扫描模式", "スキャンモード", "وضع المسح"],
        "scan.mode.drag": ["Проведи по шкале или нажми на режим", "Drag the dial or tap a mode", "Desliza la escala o toca un modo", "Faites glisser la molette ou touchez un mode", "Skala ziehen oder Modus antippen", "Scorri la ghiera o tocca una modalità", "Arraste o seletor ou toque no modo", "滑动刻度或轻点模式", "ダイヤルを動かすかモードをタップ", "اسحب القرص أو اضغط على الوضع"],
        "auth.reason": ["Доступ к твоим документам", "Access to your documents", "Acceso a tus documentos", "Accès à vos documents", "Zugriff auf deine Dokumente", "Accesso ai tuoi documenti", "Acesso aos seus documentos", "访问你的文档", "書類へのアクセス", "الوصول إلى مستنداتك"]
    ]
}

let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
let ciContext = CIContext(options: [.cacheIntermediates: false])
// Limit concurrent full-resolution work: a burst of edits must not allocate several HQ buffers.
private let imageWorkQueue = DispatchQueue(label: "nps.image-work", qos: .userInitiated)

func draftThumbnail(at url: URL) -> UIImage? {
    let options = [kCGImageSourceShouldCache: false] as CFDictionary
    guard let source = CGImageSourceCreateWithURL(url as CFURL, options) else { return nil }
    let thumbnailOptions = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                            kCGImageSourceCreateThumbnailWithTransform: true,
                            kCGImageSourceThumbnailMaxPixelSize: 280,
                            kCGImageSourceShouldCacheImmediately: true] as CFDictionary
    guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, thumbnailOptions) else { return nil }
    return UIImage(cgImage: image)
}
let fullQuad = [CGPoint(x: 0.03, y: 0.03), CGPoint(x: 0.97, y: 0.03), CGPoint(x: 0.97, y: 0.97), CGPoint(x: 0.03, y: 0.97)]

/// Тяжёлую работу уводим с главного потока, чтобы интерфейс не замирал.
func runInBackground<T>(_ work: @escaping () -> T) async -> T {
    await withCheckedContinuation { continuation in
        imageWorkQueue.async {
            continuation.resume(returning: autoreleasepool { work() })
        }
    }
}

/// Cancellation is checked on the worker queue, not only before enqueuing.
/// Saves/exports still use runInBackground and are never silently discarded.
private final class WorkCancellation: @unchecked Sendable {
    private let lock = NSLock()
    private var stopped = false
    func cancel() { lock.lock(); stopped = true; lock.unlock() }
    var isCancelled: Bool { lock.lock(); defer { lock.unlock() }; return stopped }
}

func runDisposableImageWork<T>(_ work: @escaping () -> T) async -> T? {
    let cancellation = WorkCancellation()
    return await withTaskCancellationHandler(operation: {
        await withCheckedContinuation { continuation in
            imageWorkQueue.async {
                guard !cancellation.isCancelled else {
                    continuation.resume(returning: nil)
                    return
                }
                let result = autoreleasepool { work() }
                continuation.resume(returning: cancellation.isCancelled ? nil : result)
            }
        }
    }, onCancel: { cancellation.cancel() })
}

/// Свободное имя файла: ничего не перезаписываем молча.
func freeURL(_ name: String) -> URL {
    var url = docs.appendingPathComponent("\(name).pdf")
    var n = 2
    while FileManager.default.fileExists(atPath: url.path) {
        url = docs.appendingPathComponent("\(name) (\(n)).pdf")
        n += 1
    }
    return url
}

func autoNamedScan(_ original: URL) -> URL {
    guard UserDefaults.standard.bool(forKey: "autoNameScans"),
          let document = PDFDocument(url: original),
          let text = document.page(at: 0)?.string else { return original }
    let invalid = CharacterSet.controlCharacters.union(CharacterSet(charactersIn: "/\\:*?\"<>|"))
    for line in text.components(separatedBy: .newlines).prefix(20) {
        let clean = line.components(separatedBy: invalid).joined(separator: " ")
            .split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
            .trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: ".")))
        guard clean.count >= 4, clean.rangeOfCharacter(from: .letters) != nil else { continue }
        let name = String(clean.prefix(55))
        let destination = freeURL(name)
        do {
            try FileManager.default.moveItem(at: original, to: destination)
            return destination
        } catch { return original }
    }
    return original
}

func stamp() -> String {
    let f = DateFormatter()
    f.locale = Locale(identifier: "en_US_POSIX")
    f.dateFormat = "yyyy-MM-dd HH-mm-ss"
    return f.string(from: Date())
}

func fileDate(_ url: URL, _ key: URLResourceKey) -> Date {
    let values = try? url.resourceValues(forKeys: [key])
    return (key == .creationDateKey ? values?.creationDate : values?.contentModificationDate) ?? .distantPast
}

/// Создаёт PDF по одной странице за раз: изображения не накапливаются в PDFDocument.
enum PDFFileBuilder {
    static let pageRect = CGRect(x: 0, y: 0, width: 595.2, height: 841.8) // A4, points

    static var searchableOnSave: Bool {
        (UserDefaults.standard.object(forKey: "searchablePDFOnSave") as? Bool) ?? true
    }

    static func draw(_ cgImage: CGImage, in context: UIGraphicsPDFRendererContext, searchable: Bool = false) {
        context.beginPage()
        let source = CGSize(width: cgImage.width, height: cgImage.height)
        let scale = min(pageRect.width / source.width, pageRect.height / source.height)
        let size = CGSize(width: source.width * scale, height: source.height * scale)
        let imageRect = CGRect(x: (pageRect.width - size.width) / 2,
                               y: (pageRect.height - size.height) / 2,
                               width: size.width, height: size.height)
        UIImage(cgImage: cgImage).draw(in: imageRect)
        // OCR runs during PDF export, never during live capture.
        if searchable {
            addTextLayer(cgImage, in: imageRect, context: context.cgContext)
        }

    }

    /// Невидимый распознанный текст поверх картинки: его можно искать и выделять.
    @discardableResult
    static func addTextLayer(_ image: CGImage, in rect: CGRect, context: CGContext) -> String? {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        let supported = (try? request.supportedRecognitionLanguages()) ?? []
        let preferred = ["ru-RU", "en-US"].filter { supported.contains($0) }
        if !preferred.isEmpty { request.recognitionLanguages = preferred }
        request.usesLanguageCorrection = true
        guard (try? VNImageRequestHandler(cgImage: image).perform([request])) != nil else { return nil }
        var lines: [String] = []
        for observation in request.results ?? [] {
            guard let text = observation.topCandidates(1).first?.string else { continue }
            lines.append(text)
            let box = observation.boundingBox
            let height = box.height * rect.height
            let font = UIFont.systemFont(ofSize: max(1, height * 0.8))
            let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [.font: font]))
            let width = CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
            guard width > 0 else { continue }
            context.saveGState()
            context.translateBy(x: rect.minX + box.minX * rect.width,
                                y: rect.minY + (1 - box.minY) * rect.height - height * 0.2)
            context.scaleBy(x: box.width * rect.width / width, y: -1)
            context.textMatrix = .identity
            context.textPosition = .zero
            context.setTextDrawingMode(.invisible)
            CTLineDraw(line, context)
            context.restoreGState()
        }
        return lines.joined(separator: "\n")
    }

    // A two-sided ID is an explicit export choice, never an automatic
    // destructive transformation of a normal multi-page scan.
    static func writeIDPair(imageURLs: [URL], to destination: URL, searchable: Bool) throws -> Int {
        guard imageURLs.count == 2 else { return 0 }
        let temporary = destination.deletingLastPathComponent()
            .appendingPathComponent(".scanpro-id-\(UUID().uuidString).pdf")
        let margin: CGFloat = 42
        let gap: CGFloat = 28
        let slotHeight = (pageRect.height - 2 * margin - gap) / 2
        var written = 0
        do {
            try UIGraphicsPDFRenderer(bounds: pageRect).writePDF(to: temporary) { context in
                context.beginPage()
                for (index, url) in imageURLs.enumerated() {
                    autoreleasepool {
                        guard let provider = CGDataProvider(url: url as CFURL),
                              let image = CGImage(jpegDataProviderSource: provider, decode: nil,
                                                  shouldInterpolate: true, intent: .defaultIntent) else { return }
                        let slot = CGRect(x: margin, y: margin + CGFloat(index) * (slotHeight + gap),
                                          width: pageRect.width - 2 * margin, height: slotHeight)
                        let scale = min(slot.width / CGFloat(image.width), slot.height / CGFloat(image.height))
                        let size = CGSize(width: CGFloat(image.width) * scale, height: CGFloat(image.height) * scale)
                        let rect = CGRect(x: slot.midX - size.width / 2, y: slot.midY - size.height / 2,
                                          width: size.width, height: size.height)
                        UIImage(cgImage: image).draw(in: rect)
                        if searchable { addTextLayer(image, in: rect, context: context.cgContext) }
                        written += 1
                    }
                }
            }
            guard written == 2, let pdf = PDFDocument(url: temporary), pdf.pageCount == 1 else {
                try? FileManager.default.removeItem(at: temporary)
                return 0
            }
            if FileManager.default.fileExists(atPath: destination.path) {
                _ = try FileManager.default.replaceItemAt(destination, withItemAt: temporary)
            } else {
                try FileManager.default.moveItem(at: temporary, to: destination)
            }
            return written
        } catch {
            try? FileManager.default.removeItem(at: temporary)
            throw error
        }
    }

    /// Одна страница A4 из фото (для добавления в готовый PDF).
    static func pageData(_ image: UIImage) -> Data? {
        guard let cgImage = image.cgImage else { return nil }
        return UIGraphicsPDFRenderer(bounds: pageRect).pdfData { draw(cgImage, in: $0) }
    }

    @discardableResult
    static func write(imageURLs: [URL], to destination: URL, searchable: Bool = false, progress: ((Int) -> Void)? = nil) throws -> Int {
        let temporary = destination.deletingLastPathComponent()
            .appendingPathComponent(".scanpro-\(UUID().uuidString).pdf")
        let renderer = UIGraphicsPDFRenderer(bounds: pageRect)
        var written = 0

        do {
            try renderer.writePDF(to: temporary) { context in
                for imageURL in imageURLs {
                    autoreleasepool {
                        // JPEG кладётся в PDF как есть, без распаковки и повторного сжатия
                        guard let provider = CGDataProvider(url: imageURL as CFURL),
                              let cgImage = CGImage(jpegDataProviderSource: provider, decode: nil,
                                                    shouldInterpolate: true, intent: .defaultIntent) else { return }
                        draw(cgImage, in: context, searchable: searchable)
                        written += 1
                        progress?(written)
                    }
                }
            }
            guard written > 0 else {
                try? FileManager.default.removeItem(at: temporary)
                return 0
            }
            if FileManager.default.fileExists(atPath: destination.path) {
                _ = try FileManager.default.replaceItemAt(destination, withItemAt: temporary)
            } else {
                try FileManager.default.moveItem(at: temporary, to: destination)
            }
            return written
        } catch {
            try? FileManager.default.removeItem(at: temporary)
            throw error
        }
    }
}

// Углы: верх-лево, верх-право, низ-право, низ-лево; (0,0) сверху слева
func corners(_ r: VNRectangleObservation) -> [CGPoint] {
    [r.topLeft, r.topRight, r.bottomRight, r.bottomLeft].map { CGPoint(x: $0.x, y: 1 - $0.y) }
}

/// Берём только лист, который накрывает центр кадра. Всё, что висит или лежит сбоку, игнорируем.
func centerDocument(_ handler: VNImageRequestHandler, confidence: Float) -> [CGPoint]? {
    func polygonArea(_ points: [CGPoint]) -> CGFloat {
        guard points.count == 4 else { return 0 }
        var sum: CGFloat = 0
        for i in 0..<4 {
            let a = points[i], b = points[(i + 1) % 4]
            sum += a.x * b.y - b.x * a.y
        }
        return abs(sum) * 0.5
    }
    func validCentered(_ points: [CGPoint]) -> Bool {
        guard points.count == 4, points.allSatisfy({
            $0.x.isFinite && $0.y.isFinite && (0...1).contains($0.x) && (0...1).contains($0.y)
        }), polygonArea(points) >= 0.035 else { return false }
        var sign: CGFloat = 0
        for i in 0..<4 {
            let a = points[i], b = points[(i + 1) % 4], c = points[(i + 2) % 4]
            guard hypot(b.x - a.x, b.y - a.y) >= 0.06 else { return false }
            let cross = (b.x - a.x) * (c.y - b.y) - (b.y - a.y) * (c.x - b.x)
            guard abs(cross) > 0.0005 else { return false }
            if i == 0 { sign = cross }
            else if sign * cross <= 0 { return false }
        }
        var path = Path()
        path.addLines(points)
        path.closeSubpath()
        return path.contains(CGPoint(x: 0.5, y: 0.5))
    }
    let segmentation = VNDetectDocumentSegmentationRequest()
    try? handler.perform([segmentation])
    // Под углом confidence часто ниже — даём сегментации больше шансов (она точнее прямоугольников).
    if let found = segmentation.results?.first, found.confidence > max(0.25, confidence - 0.15) {
        let points = corners(found)
        if validCentered(points) { return points }
    }
    // нейросеть выбрала не тот лист: ищем все прямоугольники и берём тот, что в центре
    // При сильном угле углы сильно отклоняются от 90° — tolerance до максимума 45°.
    let rectangles = VNDetectRectanglesRequest()
    rectangles.maximumObservations = 16
    rectangles.minimumSize = 0.12
    rectangles.minimumAspectRatio = 0.25
    rectangles.maximumAspectRatio = 1.0
    rectangles.quadratureTolerance = 45
    rectangles.minimumConfidence = 0.25
    try? handler.perform([rectangles])
    func score(_ r: VNRectangleObservation) -> CGFloat {
        polygonArea(corners(r)) * (0.5 + 0.5 * CGFloat(r.confidence))
    }
    return (rectangles.results ?? [])
        .filter { validCentered(corners($0)) && polygonArea(corners($0)) < 0.97 }
        .max { score($0) < score($1) }
        .map { corners($0) }
}

/// Режим «Книга»: ищем тень корешка внутри рамки и обрезаем по ней, оставляя страницу в центре кадра.
/// side: сторона, где оказался корешок (1 правая, 3 левая), nil — корешок не найден.
func detectedGutter(_ quad: [CGPoint], in cg: CGImage, centered: Bool = false) -> (top: CGPoint, bottom: CGPoint)? {
    guard quad.count == 4, cg.width > 0, cg.height > 0 else { return nil }
    let width = 600, height = max(1, 600 * cg.height / max(1, cg.width))
    var gray = [UInt8](repeating: 0, count: width * height)
    gray.withUnsafeMutableBytes { buffer in
        if let context = CGContext(data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8,
                                   bytesPerRow: width, space: CGColorSpaceCreateDeviceGray(),
                                   bitmapInfo: CGImageAlphaInfo.none.rawValue) {
            context.draw(cg, in: CGRect(x: 0, y: 0, width: width, height: height))
        }
    }
    func lerp(_ a: CGPoint, _ b: CGPoint, _ t: CGFloat) -> CGPoint {
        CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
    }
    // выпрямленная сетка внутри рамки
    let columns = 300, rows = 80
    var grid = [Int](repeating: 0, count: columns * rows)
    for r in 0..<rows {
        let v: CGFloat = 0.04 + 0.92 * CGFloat(r) / CGFloat(rows - 1)
        let left = lerp(quad[0], quad[3], v)
        let right = lerp(quad[1], quad[2], v)
        for c in 0..<columns {
            let p = lerp(left, right, CGFloat(c) / CGFloat(columns - 1))
            let x = min(width - 1, max(0, Int(p.x * CGFloat(width))))
            let y = min(height - 1, max(0, Int(p.y * CGFloat(height))))
            grid[r * columns + c] = Int(gray[y * width + x])
        }
    }
    // убираем тонкие тёмные линии таблиц и буквы, широкая тень корешка остаётся
    var smooth = grid
    for r in 0..<rows {
        for c in 0..<columns {
            var brightest = 0
            for k in max(0, c - 4)...min(columns - 1, c + 4) {
                brightest = max(brightest, grid[r * columns + k])
            }
            smooth[r * columns + c] = brightest
        }
    }
    var bestScore = centered ? 18 : 10 // Require stronger evidence for automatic spread splitting.
    var best: (top: CGFloat, bottom: CGFloat)?
    var dips = [Int](repeating: 0, count: rows)
    let candidateColumns = centered ? 105..<195 : 24..<276
    for c in candidateColumns {
        for slant in stride(from: -18, through: 18, by: 2) {
            for r in 0..<rows {
                let shift: Double = Double(slant) * (Double(r) / Double(rows - 1) - 0.5)
                let x = min(columns - 1, max(0, Int((Double(c) + shift).rounded())))
                let row = r * columns
                let before = smooth[row + max(0, x - 18)]
                let after = smooth[row + min(columns - 1, x + 18)]
                dips[r] = min(before, after) - smooth[row + x]
            }
            // провал должен тянуться минимум по 65% высоты листа
            let score = dips.sorted()[rows * 35 / 100]
            if score > bestScore {
                bestScore = score
                best = (CGFloat(c - slant / 2) / CGFloat(columns - 1), CGFloat(c + slant / 2) / CGFloat(columns - 1))
            }
        }
    }
    guard let line = best else { return nil }
    let top = lerp(quad[0], quad[1], min(1, max(0, line.top)))
    let bottom = lerp(quad[3], quad[2], min(1, max(0, line.bottom)))
    return (top, bottom)
}

func trimAtGutter(_ quad: [CGPoint], in cg: CGImage) -> (quad: [CGPoint], side: Int?) {
    guard let gutter = detectedGutter(quad, in: cg) else { return (quad, nil) }
    let top = gutter.top, bottom = gutter.bottom
    let t = abs(bottom.y - top.y) > 0.001 ? min(1, max(0, (0.5 - top.y) / (bottom.y - top.y))) : 0.5
    let gutterX = top.x + (bottom.x - top.x) * t
    if gutterX > 0.5 { return ([quad[0], top, bottom, quad[3]], 1) }
    return ([top, quad[1], quad[2], bottom], 3)
}

/// Перспектива: точка листа (u, v от 0 до 1) ↔ точка на фото. Углы по часовой с верхнего левого.
struct Homography {
    let a, b, c, d, e, f, g, h: Double

    init?(_ q: [CGPoint]) {
        let x0 = Double(q[0].x), y0 = Double(q[0].y), x1 = Double(q[1].x), y1 = Double(q[1].y)
        let x2 = Double(q[2].x), y2 = Double(q[2].y), x3 = Double(q[3].x), y3 = Double(q[3].y)
        let dx1: Double = x1 - x2, dx2: Double = x3 - x2
        let dx3: Double = x0 - x1 + x2 - x3
        let dy1: Double = y1 - y2, dy2: Double = y3 - y2
        let dy3: Double = y0 - y1 + y2 - y3
        let den: Double = dx1 * dy2 - dx2 * dy1
        guard abs(den) > 0.000001 else { return nil }
        let pg: Double = (dx3 * dy2 - dx2 * dy3) / den
        let ph: Double = (dx1 * dy3 - dx3 * dy1) / den
        g = pg
        h = ph
        a = x1 - x0 + pg * x1
        b = x3 - x0 + ph * x3
        c = x0
        d = y1 - y0 + pg * y1
        e = y3 - y0 + ph * y3
        f = y0
    }

    func map(_ u: Double, _ v: Double) -> (x: Double, y: Double) {
        let w: Double = g * u + h * v + 1
        return ((a * u + b * v + c) / w, (d * u + e * v + f) / w)
    }

    func unmap(_ x: Double, _ y: Double) -> (u: Double, v: Double) {
        let m0: Double = e - f * h, m1: Double = c * h - b, m2: Double = b * f - c * e
        let m3: Double = f * g - d, m4: Double = a - c * g, m5: Double = c * d - a * f
        let m6: Double = d * h - e * g, m7: Double = b * g - a * h, m8: Double = a * e - b * d
        let w: Double = m6 * x + m7 * y + m8
        return ((m0 * x + m1 * y + m2) / w, (m3 * x + m4 * y + m5) / w)
    }
}

/// Настоящее отношение ширины листа к высоте по четырём углам и примерному фокусу камеры.
func trueAspect(_ q: [CGPoint], center: CGPoint, focal: Double) -> CGFloat? {
    func vector(_ p: CGPoint) -> [Double] { [Double(p.x - center.x), Double(p.y - center.y), 1] }
    func cross(_ a: [Double], _ b: [Double]) -> [Double] {
        let x: Double = a[1] * b[2] - a[2] * b[1]
        let y: Double = a[2] * b[0] - a[0] * b[2]
        let z: Double = a[0] * b[1] - a[1] * b[0]
        return [x, y, z]
    }
    func dot(_ a: [Double], _ b: [Double]) -> Double {
        var sum: Double = 0
        for i in 0..<3 { sum += a[i] * b[i] }
        return sum
    }
    let m1 = vector(q[0]), m2 = vector(q[1]), m3 = vector(q[3]), m4 = vector(q[2])
    let diagonal = cross(m1, m4)
    let down2 = dot(cross(m2, m4), m3), down3 = dot(cross(m3, m4), m2)
    guard abs(down2) > 0.000001, abs(down3) > 0.000001, focal > 0 else { return nil }
    let k2: Double = dot(diagonal, m3) / down2
    let k3: Double = dot(diagonal, m2) / down3
    func squared(_ k: Double, _ m: [Double]) -> Double {
        let x: Double = (k * m[0] - m1[0]) / focal
        let y: Double = (k * m[1] - m1[1]) / focal
        let z: Double = k - 1
        return x * x + y * y + z * z
    }
    let height = squared(k3, m3)
    guard height > 0 else { return nil }
    return CGFloat((squared(k2, m2) / height).squareRoot())
}

func upright(_ img: UIImage) -> UIImage {
    // Больше пикселей: при сильном угле после perspectiveCorrection детали не теряются.
    let k = min(1, 6400 / max(img.size.width, img.size.height))
    let size = CGSize(width: img.size.width * k, height: img.size.height * k)
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    format.opaque = true
    return UIGraphicsImageRenderer(size: size, format: format).image { _ in img.draw(in: CGRect(origin: .zero, size: size)) }
}

// Estimate slowly varying paper illumination at low resolution, then correct the
// full-resolution scan without blurring letters or colored stamps.
private enum PaperIllumination {
    static let kernel = CIColorKernel(source: """
        kernel vec4 normalizePaper(__sample pixel, __sample paper, float amount) {
            vec3 weights = vec3(0.2126, 0.7152, 0.0722);
            float white = dot(paper.rgb, weights);
            float light = dot(pixel.rgb, weights);
            float confidence = smoothstep(0.11, 0.42, white);
            float chroma = max(max(pixel.r, pixel.g), pixel.b) - min(min(pixel.r, pixel.g), pixel.b);
            float neutral = 1.0 - smoothstep(0.045, 0.22, chroma);
            float gain = clamp(0.98 / max(white, 0.12), 1.0, 3.2);
            vec3 corrected = clamp(pixel.rgb * gain, 0.0, 1.0);
            float paperMask = smoothstep(0.69, 0.94, light * gain) * neutral;
            corrected = mix(corrected, vec3(1.0), paperMask * 0.84);
            vec3 rgb = mix(pixel.rgb, corrected, amount * confidence * (0.50 + neutral * 0.50));
            return vec4(rgb, pixel.a);
        }
        """)

    static func correct(_ input: CIImage, amount: Double) -> CIImage {
        let bounds = input.extent
        guard amount > 0, bounds.width > 8, bounds.height > 8, let kernel else { return input }
        let factor = min(1, 480 / max(bounds.width, bounds.height))
        let small = input
            .transformed(by: CGAffineTransform(translationX: -bounds.minX, y: -bounds.minY))
            .transformed(by: CGAffineTransform(scaleX: factor, y: factor))
        let smallBounds = small.extent
        let paper = small.clampedToExtent()
            .applyingFilter("CIMorphologyMaximum", parameters: [kCIInputRadiusKey: 6.0])
            .applyingFilter("CIGaussianBlur", parameters: [kCIInputRadiusKey: 10.0])
            .cropped(to: smallBounds)
            .transformed(by: CGAffineTransform(scaleX: 1 / factor, y: 1 / factor))
            .transformed(by: CGAffineTransform(translationX: bounds.minX, y: bounds.minY))
            .clampedToExtent()
            .cropped(to: bounds)
        return kernel.apply(extent: bounds, arguments: [input, paper, NSNumber(value: amount)]) ?? input
    }
}

enum ScanFilter: Int, CaseIterable {
    case document, original, gray, blackWhite

    var title: String {
        switch self {
        case .document: return AppLanguage.text("document")
        case .original: return AppLanguage.text("original")
        case .gray: return AppLanguage.text("gray")
        case .blackWhite: return AppLanguage.text("black.white")
        }
    }
}

struct CleanupStroke: Codable, Equatable {
    let points: [CGPoint]
    let width: Double
    var paperRGB: [Double]? = nil

    var color: UIColor {
        guard let rgb = paperRGB, rgb.count == 3 else { return .white }
        return UIColor(red: CGFloat(rgb[0]), green: CGFloat(rgb[1]), blue: CGFloat(rgb[2]), alpha: 1)
    }
}

// Sample bright nearby paper outside the brush footprint rather than painting
// a conspicuous pure-white mark. This is a local color fill, not image inpainting.
func cleanupPaperColor(_ image: UIImage, points: [CGPoint], width: Double) -> [Double]? {
    guard let cg = image.cgImage, !points.isEmpty else { return nil }
    let scale = min(1, 512.0 / Double(max(cg.width, cg.height)))
    let w = max(1, Int(Double(cg.width) * scale))
    let h = max(1, Int(Double(cg.height) * scale))
    var pixels = [UInt8](repeating: 0, count: w * h * 4)
    let rendered = pixels.withUnsafeMutableBytes { buffer -> Bool in
        guard let ctx = CGContext(data: buffer.baseAddress, width: w, height: h,
                                  bitsPerComponent: 8, bytesPerRow: w * 4,
                                  space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue) else { return false }
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
        return true
    }
    guard rendered else { return nil }
    let radius = max(3, width * Double(min(w, h)) * 0.8)
    var samples: [(Double, Double, Double, Double)] = []
    let step = max(1, points.count / 24)
    for i in stride(from: 0, to: points.count, by: step) {
        let p = points[i]
        for ring in [1.0, 1.5] {
            for k in 0..<12 {
                let angle = Double(k) * .pi / 6
                let x = Int(Double(p.x) * Double(w) + cos(angle) * radius * ring)
                let y = Int(Double(p.y) * Double(h) + sin(angle) * radius * ring)
                guard x >= 0, x < w, y >= 0, y < h else { continue }
                let offset = (y * w + x) * 4
                let r = Double(pixels[offset]) / 255, g = Double(pixels[offset + 1]) / 255, b = Double(pixels[offset + 2]) / 255
                samples.append((r, g, b, 0.2126 * r + 0.7152 * g + 0.0722 * b))
            }
        }
    }
    guard !samples.isEmpty else { return nil }
    samples.sort { $0.3 < $1.3 }
    let paper = samples.dropFirst(samples.count * 3 / 4)
    let n = Double(paper.count)
    return [paper.reduce(0) { $0 + $1.0 } / n, paper.reduce(0) { $0 + $1.1 } / n, paper.reduce(0) { $0 + $1.2 } / n]
}

struct Page {
    var image: UIImage
    var quad: [CGPoint]
    var turns = 0
    var zoom: CGFloat = 1
    var curved = UserDefaults.standard.bool(forKey: "book")
    var rectangularCrop = false
    var sharpen = true
    var whitening = 0.84
    var flattenLines = UserDefaults.standard.bool(forKey: "book")
    var brightness: Double = 0
    var contrast: Double = 1
    var cleanupStrokes: [CleanupStroke] = []
    var highQuality = UserDefaults.standard.bool(forKey: "highQualityScan")
    // изгиб краёв: верх, право, низ, лево (смещение середины от прямой)
    var bends = [CGPoint](repeating: .zero, count: 4)
    var filter = ScanFilter(rawValue: UserDefaults.standard.integer(forKey: "filter")) ?? .document

    /// Уже обработанная страница из PDF: рамка по краям, повторно не улучшаем.
    init(existing source: UIImage) {
        image = source
        quad = [CGPoint(x: 0, y: 0), CGPoint(x: 1, y: 0), CGPoint(x: 1, y: 1), CGPoint(x: 0, y: 1)]
        filter = .original
        flattenLines = false
        curved = false
        sharpen = false
        highQuality = false
    }

    init(_ source: UIImage) {
        image = upright(source)
        var detected: [CGPoint]?
        if let cg = image.cgImage { detected = centerDocument(VNImageRequestHandler(cgImage: cg), confidence: 0.4) }
        // A failed detection must never silently cut off the document margins.
        // Keep the complete image; the user can adjust the crop manually.
        quad = detected ?? [CGPoint(x: 0, y: 0), CGPoint(x: 1, y: 0),
                            CGPoint(x: 1, y: 1), CGPoint(x: 0, y: 1)]
        if UserDefaults.standard.bool(forKey: "book") && detected != nil, let cg = image.cgImage {
            let trimmed = trimAtGutter(quad, in: cg)
            quad = trimmed.quad
            autoBend()
            // сторона по корешку всегда прямая и стоит точно на нём
            if let side = trimmed.side { bends[side] = .zero }
        }
    }

    // режим «Книга»: ищем, где реально проходит край листа, и гнём рамку по нему
    mutating func autoBend() {
        guard let cg = image.cgImage else { return }
        let w = 800, h = max(1, 800 * cg.height / max(1, cg.width))
        var gray = [UInt8](repeating: 0, count: w * h)
        gray.withUnsafeMutableBytes { buffer in
            if let ctx = CGContext(data: buffer.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w,
                                   space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue) {
                ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
            }
        }
        func lum(_ x: CGFloat, _ y: CGFloat) -> CGFloat {
            CGFloat(gray[min(h - 1, max(0, Int(y))) * w + min(w - 1, max(0, Int(x)))])
        }
        let pts = quad.map { CGPoint(x: $0.x * CGFloat(w), y: $0.y * CGFloat(h)) }
        let center = CGPoint(x: pts.map { $0.x }.reduce(0, +) / 4, y: pts.map { $0.y }.reduce(0, +) / 4)
        let reach = w / 12
        for i in 0..<4 {
            let a = pts[Page.edges[i].0], b = pts[Page.edges[i].1]
            let length = max(1, hypot(b.x - a.x, b.y - a.y))
            var n = CGPoint(x: -(b.y - a.y) / length, y: (b.x - a.x) / length)
            if n.x * ((a.x + b.x) / 2 - center.x) + n.y * ((a.y + b.y) / 2 - center.y) < 0 { n = CGPoint(x: -n.x, y: -n.y) }
            var found: [CGFloat] = []
            for t in [0.25, 0.375, 0.5, 0.625, 0.75] as [CGFloat] {
                let p = CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
                var best: CGFloat = 18
                var offset: CGFloat?
                for step in -reach...reach {
                    let d = CGFloat(step)
                    let inside = lum(p.x + n.x * (d - 4), p.y + n.y * (d - 4))
                    let outside = lum(p.x + n.x * (d + 4), p.y + n.y * (d + 4))
                    // край: изнутри бумага светлее, чем снаружи; дальние находки штрафуем
                    let score = inside - outside - abs(d) * 0.2
                    if score > best {
                        best = score
                        offset = d
                    }
                }
                if let offset { found.append(offset / (4 * t * (1 - t))) }
            }
            if found.count < 3 { continue }
            let median = found.sorted()[found.count / 2]
            bends[i] = CGPoint(x: n.x * median / CGFloat(w), y: n.y * median / CGFloat(h))
        }
    }

    static let edges = [(0, 1), (1, 2), (3, 2), (0, 3)]

    func edge(_ i: Int, _ t: CGFloat) -> CGPoint {
        let a = quad[Page.edges[i].0], b = quad[Page.edges[i].1]
        let k = 4 * t * (1 - t)
        return CGPoint(x: a.x + (b.x - a.x) * t + bends[i].x * k, y: a.y + (b.y - a.y) * t + bends[i].y * k)
    }

    /// Размер выпрямленного листа: настоящие пропорции и без потери пикселей на ближней стороне.
    func outputSize(_ width: CGFloat, _ height: CGFloat) -> CGSize {
        func length(_ i: Int) -> CGFloat {
            var total: CGFloat = 0
            for n in 0..<20 {
                let a = edge(i, CGFloat(n) / 20), b = edge(i, CGFloat(n + 1) / 20)
                total += hypot((b.x - a.x) * width, (b.y - a.y) * height)
            }
            return total
        }
        let top = length(0), right = length(1), bottom = length(2), left = length(3)
        var ratio: CGFloat = (top + bottom) / max(1, left + right)
        let corners = quad.map { CGPoint(x: $0.x * width, y: $0.y * height) }
        let focal = Double(max(width, height) * 0.75 * zoom)
        if let real = trueAspect(corners, center: CGPoint(x: width / 2, y: height / 2), focal: focal),
           real > ratio * 0.6, real < ratio * 1.7 {
            ratio = real
        }
        let wide: CGFloat = max(max(top, bottom), max(left, right) * ratio)
        let tall: CGFloat = wide / max(0.01, ratio)
        let limit: CGFloat = highQuality ? 6400 : 4800
        let nativeLimit = min(limit, max(width, height))
        let k: CGFloat = min(1, nativeLimit / max(1, max(wide, tall)))
        return CGSize(width: (wide * k).rounded(), height: (tall * k).rounded())
    }

    /// Изогнутый лист за один проход: перспектива плюс изгиб в плоскости самого листа.
    func unwarp(_ cg: CGImage) -> CGImage? {
        let sw = cg.width, sh = cg.height
        let fw = CGFloat(sw), fh = CGFloat(sh)
        let size = outputSize(fw, fh)
        let width = Int(size.width), height = Int(size.height)
        guard width > 10, height > 10,
              let plane = Homography(quad.map { CGPoint(x: $0.x * fw, y: $0.y * fh) }) else { return nil }
        func curve(_ i: Int) -> [(Double, Double)] {
            var points: [(Double, Double)] = []
            for n in 0...64 {
                let p = edge(i, CGFloat(n) / 64)
                let flat = plane.unmap(Double(p.x * fw), Double(p.y * fh))
                points.append(i % 2 == 0 ? (flat.u, flat.v) : (flat.v, flat.u))
            }
            return points.sorted { $0.0 < $1.0 }
        }
        func value(_ table: [(Double, Double)], _ x: Double) -> Double {
            if x <= table[0].0 { return table[0].1 }
            for k in 1..<table.count where x <= table[k].0 {
                let a = table[k - 1], b = table[k]
                let t: Double = (x - a.0) / max(0.000001, b.0 - a.0)
                return a.1 + (b.1 - a.1) * t
            }
            return table[table.count - 1].1
        }
        let top = curve(0), right = curve(1), bottom = curve(2), left = curve(3)
        let us: [Double] = (0..<width).map { Double($0) / Double(width - 1) }
        let vs: [Double] = (0..<height).map { Double($0) / Double(height - 1) }
        let vTop: [Double] = us.map { value(top, $0) }
        let vBottom: [Double] = us.map { value(bottom, $0) }
        let uLeft: [Double] = vs.map { value(left, $0) }
        let uRight: [Double] = vs.map { value(right, $0) }

        var profile: [Double] = []
        if flattenLines, let raster = ScanRaster(cg, limit: 1050) {
            profile = BookLines.offsets(raster) { u, v in
                let l = value(left,v), r = value(right,v)
                let t = value(top,u), b = value(bottom,u)
                let point = plane.map(l*(1-u)+r*u, t*(1-v)+b*v)
                return (point.x/Double(sw), point.y/Double(sh))
            }
        }
        let shifts = us.map { BookLines.interpolate(profile, at: $0) }
        let space = CGColorSpaceCreateDeviceRGB()
        let info = CGImageAlphaInfo.noneSkipLast.rawValue
        var source = [UInt8](repeating: 0, count: sw * sh * 4)
        source.withUnsafeMutableBytes { buffer in
            let context = CGContext(data: buffer.baseAddress, width: sw, height: sh, bitsPerComponent: 8,
                                    bytesPerRow: sw * 4, space: space, bitmapInfo: info)
            context?.draw(cg, in: CGRect(x: 0, y: 0, width: sw, height: sh))
        }
        var target = [UInt8](repeating: 255, count: width * height * 4)
        source.withUnsafeBufferPointer { (src: UnsafeBufferPointer<UInt8>) -> Void in
            target.withUnsafeMutableBufferPointer { (dst: inout UnsafeMutableBufferPointer<UInt8>) -> Void in
                guard let input = src.baseAddress, let output = dst.baseAddress else { return }
                DispatchQueue.concurrentPerform(iterations: height) { y in
                    let fraction = vs[y]
                    let taper = min(1.0, min(fraction, 1.0-fraction)*9)
                    for x in 0..<width {
                        let v = fraction + shifts[x]*taper
                        let u: Double = us[x]
                        let flatU: Double = uLeft[y] * (1 - u) + uRight[y] * u
                        let flatV: Double = vTop[x] * (1 - v) + vBottom[x] * v
                        let p = plane.map(flatU, flatV)
                        if !p.x.isFinite || !p.y.isFinite { continue }
                        let px: Double = min(max(p.x - 0.5, 0), Double(sw - 1))
                        let py: Double = min(max(p.y - 0.5, 0), Double(sh - 1))
                        let x0 = Int(px), y0 = Int(py)
                        let x1 = min(x0 + 1, sw - 1), y1 = min(y0 + 1, sh - 1)
                        let fx: Double = px - Double(x0)
                        let fy: Double = py - Double(y0)
                        let i00 = (y0 * sw + x0) * 4, i10 = (y0 * sw + x1) * 4
                        let i01 = (y1 * sw + x0) * 4, i11 = (y1 * sw + x1) * 4
                        let o = (y * width + x) * 4
                        for k in 0..<3 {
                            let a: Double = Double(input[i00 + k])
                            let b: Double = Double(input[i10 + k])
                            let c: Double = Double(input[i01 + k])
                            let d: Double = Double(input[i11 + k])
                            let upper: Double = a + (b - a) * fx
                            let lower: Double = c + (d - c) * fx
                            let mixed: Double = upper + (lower - upper) * fy
                            output[o + k] = UInt8(min(255, max(0, mixed.rounded())))
                        }
                    }
                }
            }
        }
        return target.withUnsafeMutableBytes { buffer -> CGImage? in
            let context = CGContext(data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8,
                                    bytesPerRow: width * 4, space: space, bitmapInfo: info)
            return context?.makeImage()
        }
    }

    private func cleanedSource() -> UIImage {
        guard !cleanupStrokes.isEmpty else { return image }
        let size = image.size
        guard size.width > 0, size.height > 0 else { return image }
        let format = UIGraphicsImageRendererFormat()
        format.scale = image.scale
        format.opaque = true
        return UIGraphicsImageRenderer(size: size, format: format).image { renderer in
            image.draw(in: CGRect(origin: .zero, size: size))
            let context = renderer.cgContext
            context.setLineCap(.round)
            context.setLineJoin(.round)
            for stroke in cleanupStrokes {
                guard let first = stroke.points.first else { continue }
                context.setStrokeColor(stroke.color.cgColor)
                context.setFillColor(stroke.color.cgColor)
                let width = CGFloat(stroke.width) * min(size.width, size.height)
                let origin = CGPoint(x: first.x * size.width, y: first.y * size.height)
                if stroke.points.count == 1 {
                    context.fillEllipse(in: CGRect(x: origin.x - width / 2, y: origin.y - width / 2, width: width, height: width))
                } else {
                    context.setLineWidth(width)
                    context.beginPath()
                    context.move(to: origin)
                    for point in stroke.points.dropFirst() {
                        context.addLine(to: CGPoint(x: point.x * size.width, y: point.y * size.height))
                    }
                    context.strokePath()
                }
            }
        }
    }

    func render() -> UIImage {
        guard let cg = cleanedSource().cgImage else { return image }
        let input = CIImage(cgImage: cg)
        let w = input.extent.width, h = input.extent.height
        let p = quad.map { CGPoint(x: $0.x * w, y: (1 - $0.y) * h) }

        // Насколько сильная перспектива: чем больше перекос, тем сильнее потом дотачиваем резкость.
        let edgeLens: [CGFloat] = (0..<4).map { i in
            let a = p[Page.edges[i].0], b = p[Page.edges[i].1]
            return hypot(b.x - a.x, b.y - a.y)
        }
        // Aspect ratio alone is not perspective distortion: a flat receipt is
        // naturally long and should not receive excessive sharpening.
        let widthSkew = max(edgeLens[0], edgeLens[2]) / max(1, min(edgeLens[0], edgeLens[2]))
        let heightSkew = max(edgeLens[1], edgeLens[3]) / max(1, min(edgeLens[1], edgeLens[3]))
        var angleSkew: CGFloat = 0
        for i in 0..<4 {
            let a = p[(i + 3) % 4], b = p[i], c = p[(i + 1) % 4]
            let u = CGPoint(x: a.x - b.x, y: a.y - b.y)
            let v = CGPoint(x: c.x - b.x, y: c.y - b.y)
            let dot = abs(u.x * v.x + u.y * v.y)
            let magnitude = max(1, hypot(u.x, u.y) * hypot(v.x, v.y))
            angleSkew = max(angleSkew, min(1, dot / magnitude))
        }
        let skew = max(max(widthSkew, heightSkew), 1 + angleSkew)

        let fix = CIFilter.perspectiveCorrection()
        fix.inputImage = input
        fix.topLeft = p[0]
        fix.topRight = p[1]
        fix.bottomRight = p[2]
        fix.bottomLeft = p[3]
        var out = input
        if (flattenLines || bends.contains(where: { $0 != .zero })), let flat = unwarp(cg) {
            out = CIImage(cgImage: flat)
        } else if let corrected = fix.outputImage, corrected.extent.width > 1, corrected.extent.height > 1 {
            let size = outputSize(w, h)
            let scaled = corrected.transformed(by: CGAffineTransform(scaleX: size.width / corrected.extent.width,
                                                                     y: size.height / corrected.extent.height))
            // Preserve the selected border rather than shaving pixels off every side.
            out = scaled.cropped(to: scaled.extent.integral)
        }

        if filter != .original {
            out = PaperIllumination.correct(out, amount: whitening)
            let f = CIFilter.documentEnhancer()
            f.inputImage = out
            f.amount = highQuality ? 0.6 : 0.85
            out = f.outputImage ?? out
        }
        if filter == .gray || filter == .blackWhite {
            let mono = CIFilter.photoEffectMono()
            mono.inputImage = out
            out = mono.outputImage ?? out
        }

        // Резкость выше, особенно после сильного выпрямления (там теряются высокие частоты).
        let baseSharp: Float = sharpen ? (highQuality ? 0.45 : 0.85) : 0
        let skewFactor = Float(max(0, min(0.45, (Double(skew) - 1.15) * 0.6)))
        let extra: Float = sharpen ? (highQuality ? skewFactor * 0.5 : skewFactor) : 0
        let sharp = CIFilter.sharpenLuminance()
        sharp.inputImage = out
        sharp.sharpness = baseSharp + extra
        out = sharp.outputImage?.cropped(to: out.extent) ?? out

        // Лёгкий unsharp mask дополнительно поднимает контраст букв после perspective warp.
        if sharpen {
            let unsharp = CIFilter.unsharpMask()
            unsharp.inputImage = out
            unsharp.radius = highQuality ? 1.1 : 1.6
            unsharp.intensity = (highQuality ? 0.2 : 0.45) + extra * 0.4
            out = unsharp.outputImage?.cropped(to: out.extent) ?? out
        }

        if filter == .blackWhite {
            let threshold = CIFilter.colorThreshold()
            threshold.inputImage = out
            threshold.threshold = 0.55
            out = threshold.outputImage?.cropped(to: out.extent) ?? out
        }
        if brightness != 0 || contrast != 1 {
            let adjustment = CIFilter.colorControls()
            adjustment.inputImage = out
            adjustment.brightness = Float(brightness)
            adjustment.contrast = Float(contrast)
            out = adjustment.outputImage?.cropped(to: out.extent) ?? out
        }
        let sides: [CGImagePropertyOrientation] = [.up, .right, .down, .left]
        out = out.oriented(sides[turns % 4])
        guard let result = ciContext.createCGImage(out, from: out.extent) else { return image }
        return UIImage(cgImage: result)
    }
}

// UI factors are relative to the wide camera. AVFoundation factors are
// relative to the widest constituent of a virtual back camera.
struct LensScale: Equatable {
    let wide: CGFloat
    let minimum: CGFloat
    let maximum: CGFloat
    let mainMM: Int
    let stops: [CGFloat]

    init(wide: CGFloat, lower: CGFloat, upper: CGFloat, mainMM: Int, switches: [CGFloat]) {
        let base = max(1, wide)
        self.wide = base
        minimum = lower / base
        maximum = upper / base
        self.mainMM = mainMM
        var values: [CGFloat] = [1,2,3]
        if lower < base { values.append(lower/base) }
        values += switches.map { $0/base }
        var unique: [CGFloat] = []
        for v in values.sorted() where v >= lower/base && v <= upper/base {
            if !unique.contains(where: { abs($0-v)<0.035 }) { unique.append(v) }
        }
        stops = unique
    }
    var focalLengths: [Int] {
        [24,28,35].filter { mm in
            let factor = CGFloat(mm)/CGFloat(mainMM)
            return mm != mainMM && factor >= minimum && factor <= maximum
        }
    }
    func hardware(_ displayed: CGFloat) -> CGFloat {
        min(maximum, max(minimum, displayed))*wide
    }
    static let preview = LensScale(wide: 1, lower: 1, upper: 3, mainMM: 24, switches: [])

    static func read(_ device: AVCaptureDevice) -> LensScale {
        let switches = device.virtualDeviceSwitchOverVideoZoomFactors.map { CGFloat($0.doubleValue) }
        let ultra = device.constituentDevices.contains { $0.deviceType == .builtInUltraWideCamera }
        let wide = ultra ? (switches.first ?? 2) : 1
        let primary = device.constituentDevices.first { $0.deviceType == .builtInWideAngleCamera } ?? device
        let degrees = Double(primary.activeFormat.videoFieldOfView)
        // Estimate the full-frame equivalent from the horizontal field of view and aspect ratio.
        let dim = CMVideoFormatDescriptionGetDimensions(primary.activeFormat.formatDescription)
        let ratio = Double(dim.height)/Double(max(dim.width,1))
        let filmWidth = hypot(36.0,24.0)/sqrt(1 + ratio*ratio)
        let guess = degrees > 20 && degrees < 120 ? filmWidth/(2*tan(degrees * .pi / 360)) : 24
        let nominal = (23...25).contains(guess) ? 24 : Int(min(35,max(20,guess.rounded())))
        return LensScale(wide: wide, lower: device.minAvailableVideoZoomFactor,
                         upper: min(device.maxAvailableVideoZoomFactor,device.activeFormat.videoMaxZoomFactor),
                         mainMM: nominal, switches: switches)
    }
}

final class CameraModel: NSObject, ObservableObject, AVCaptureVideoDataOutputSampleBufferDelegate, AVCapturePhotoCaptureDelegate {
    @Published private(set) var guide: CaptureGuide?
    @Published private(set) var frameAspect: CGFloat = 3.0 / 4.0
    private var lastFrameAspect: CGFloat = 3.0 / 4.0
    @Published var denied = false
    @Published var auto = true {
        didSet {
            let enabled = auto
            queue.async {
                self.autoEnabled = enabled
                self.resetTracking()
            }
        }
    }
    // 0 выкл, 1 вкл, 2 авто; запоминается между страницами и запусками
    @Published var flash = UserDefaults.standard.integer(forKey: "flash") {
        didSet { UserDefaults.standard.set(flash, forKey: "flash") }
    }
    @Published private(set) var zoom: CGFloat = 1
    @Published private(set) var lens = LensScale.preview
    private var scale = LensScale.preview
    var onPhoto: ((UIImage, Bool) -> Void)?
    let session = AVCaptureSession()
    private let photo = AVCapturePhotoOutput()
    private let video = AVCaptureVideoDataOutput()
    private let queue = DispatchQueue(label: "camera")
    private var configured = false
    private var captureHighQuality = false
    private var lifecycle: UInt64 = 0
    private var captureAttempt: UInt64 = 0
    private var pendingPhotoID: Int64?
    private var automaticCapturePaused = false
    private var autoEnabled = true
    private var anchor: [CGPoint] = []
    private var smoothed: [CGPoint] = []
    private var stableSince: TimeInterval?
    private var lastDetectionAt: TimeInterval = 0
    private var focusedForAnchor = false
    private var awaitingNextPage = false
    private var latestSignature: [Double] = []
    private var capturedSignature: [Double] = []
    private var requirePageChange = false
    private var changeSince: TimeInterval?
    private var missingSince: TimeInterval?

    private func resetTracking() {
        anchor = []
        smoothed = []
        stableSince = nil
        lastDetectionAt = 0
        focusedForAnchor = false
    }
    private var busy = false
    private var readyAt = Date()

    func start(requireNewPage: Bool = false) {
        #if targetEnvironment(simulator)
        return
        #endif
        queue.async {
            self.lifecycle &+= 1
            let generation = self.lifecycle
            self.invalidateCapture()
            AVCaptureDevice.requestAccess(for: .video) { ok in
                self.queue.async {
                    guard self.lifecycle == generation else { return }
                    DispatchQueue.main.async { self.denied = !ok }
                    guard ok else { return }
                    self.configure()
                    guard self.configured else { return }
                    self.resetTracking()
                    self.awaitingNextPage = false
                    self.requirePageChange = requireNewPage
                    self.changeSince = nil
                    self.missingSince = nil
                    self.readyAt = Date().addingTimeInterval(1.5)
                    if !self.session.isRunning { self.session.startRunning() }
                }
            }
        }
    }

    private func invalidateCapture() {
        captureAttempt &+= 1
        pendingPhotoID = nil
        busy = false
    }

    func stop() {
        queue.async {
            self.lifecycle &+= 1
            self.invalidateCapture()
            self.awaitingNextPage = true
            self.resetTracking()
            if self.session.isRunning { self.session.stopRunning() }
            DispatchQueue.main.async { if self.guide != nil { self.guide = nil } }
        }
    }

    private func configure() {
        if configured { return }
        let types: [AVCaptureDevice.DeviceType] = [.builtInTripleCamera, .builtInDualWideCamera, .builtInDualCamera, .builtInWideAngleCamera]
        let discovery = AVCaptureDevice.DiscoverySession(deviceTypes: types, mediaType: .video, position: .back)
        let inputs = discovery.devices.compactMap { try? AVCaptureDeviceInput(device: $0) }
        guard let input = inputs.first(where: { session.canAddInput($0) }) else {
            DispatchQueue.main.async { self.denied = true }
            return
        }
        let device = input.device
        session.beginConfiguration()
        session.sessionPreset = .photo
        guard session.canAddInput(input) else { session.commitConfiguration(); return }
        session.addInput(input)
        guard session.canAddOutput(photo) else {
            session.removeInput(input)
            session.commitConfiguration()
            return
        }
        session.addOutput(photo)
        photo.maxPhotoQualityPrioritization = .quality
        video.alwaysDiscardsLateVideoFrames = true
        video.setSampleBufferDelegate(self, queue: queue)
        if session.canAddOutput(video) { session.addOutput(video) }
        for c in [photo.connection(with: .video), video.connection(with: .video)] {
            if let c, c.isVideoRotationAngleSupported(90) { c.videoRotationAngle = 90 }
        }
        session.commitConfiguration()
        let sizes = device.activeFormat.supportedMaxPhotoDimensions
        if let largest = sizes.max(by: { Int($0.width) * Int($0.height) < Int($1.width) * Int($1.height) }) {
            photo.maxPhotoDimensions = largest
        }
        scale = LensScale.read(device)
        if (try? device.lockForConfiguration()) != nil {
            if device.isFocusModeSupported(.continuousAutoFocus) { device.focusMode = .continuousAutoFocus }
            device.videoZoomFactor = scale.hardware(1)
            device.unlockForConfiguration()
        }
        let readout = scale, applied = device.videoZoomFactor / scale.wide
        DispatchQueue.main.async { self.lens = readout; self.zoom = applied }
        configured = true
    }

    func setZoom(_ value: CGFloat) {
        #if targetEnvironment(simulator)
        zoom = lens.hardware(value) / lens.wide
        #else
        queue.async {
            guard !self.busy, !self.awaitingNextPage,
                  let device = (self.session.inputs.first as? AVCaptureDeviceInput)?.device,
                  (try? device.lockForConfiguration()) != nil else { return }
            let target = self.scale.hardware(value)
            device.videoZoomFactor = min(device.maxAvailableVideoZoomFactor, max(device.minAvailableVideoZoomFactor,target))
            let applied = device.videoZoomFactor / self.scale.wide
            device.unlockForConfiguration()
            self.resetTracking()
            self.readyAt = Date().addingTimeInterval(0.55)
            DispatchQueue.main.async { self.zoom = applied; self.guide = nil }
        }
        #endif
    }

    func setModeDialVisible(_ visible: Bool) {
        queue.async {
            self.automaticCapturePaused = visible
            if visible { self.invalidateCapture() }
            self.resetTracking()
            self.readyAt = Date().addingTimeInterval(1)
        }
    }

    func resetForModeChange() {
        queue.async {
            self.invalidateCapture()
            self.resetTracking()
            self.readyAt = Date().addingTimeInterval(1.5)
        }
    }

    func shoot() { queue.async { self.capture() } }

    private func capture() {
        if busy || awaitingNextPage || automaticCapturePaused || !session.isRunning { return }
        guard let connection = photo.connection(with: .video), connection.isActive else { return }
        busy = true
        captureAttempt &+= 1
        capturedSignature = latestSignature
        captureHighQuality = UserDefaults.standard.bool(forKey: "highQualityScan")
        takeWhenSharp(attempt: 0, token: captureAttempt)
    }

    // не щёлкаем, пока камера ещё наводится (ждём не дольше 2 секунд)
    private func takeWhenSharp(attempt: Int, token: UInt64) {
        guard token == captureAttempt, busy else { return }
        guard session.isRunning, !awaitingNextPage, !automaticCapturePaused else {
            busy = false
            return
        }
        let device = (session.inputs.first as? AVCaptureDeviceInput)?.device
        let waitLimit = captureHighQuality ? 30 : 20
        if attempt < waitLimit, let device, device.isAdjustingFocus || device.isAdjustingExposure {
            queue.asyncAfter(deadline: .now() + 0.1) { self.takeWhenSharp(attempt: attempt + 1, token: token) }
            return
        }
        let settings = AVCapturePhotoSettings()
        let dimensions = photo.maxPhotoDimensions
        if dimensions.width > 0 && dimensions.height > 0 { settings.maxPhotoDimensions = dimensions }
        settings.photoQualityPrioritization = .quality
        let wanted: [AVCaptureDevice.FlashMode] = [.off, .on, .auto]
        let mode = wanted[min(max(UserDefaults.standard.integer(forKey: "flash"), 0), 2)]
        if photo.supportedFlashModes.contains(mode) { settings.flashMode = mode }
        guard let connection = photo.connection(with: .video), connection.isActive else {
            invalidateCapture()
            return
        }
        pendingPhotoID = settings.uniqueID
        photo.capturePhoto(with: settings, delegate: self)
    }

    // Tiny luminance fingerprint. Mean removal reduces sensitivity to exposure shifts.
    private func frameSignature(_ buffer: CVPixelBuffer) -> [Double] {
        let input = CIImage(cvPixelBuffer: buffer)
        let extent = input.extent
        guard extent.width > 0, extent.height > 0 else { return [] }
        let center = extent.insetBy(dx: extent.width * 0.15, dy: extent.height * 0.15)
        let image = input.cropped(to: center)
            .transformed(by: CGAffineTransform(translationX: -center.minX, y: -center.minY))
            .transformed(by: CGAffineTransform(scaleX: 16 / center.width, y: 16 / center.height))
        var pixels = [UInt8](repeating: 0, count: 16 * 16 * 4)
        pixels.withUnsafeMutableBytes { bytes in
            if let base = bytes.baseAddress {
                ciContext.render(image, toBitmap: base, rowBytes: 16 * 4,
                                 bounds: CGRect(x: 0, y: 0, width: 16, height: 16),
                                 format: .RGBA8, colorSpace: CGColorSpaceCreateDeviceRGB())
            }
        }
        var luminance: [Double] = []
        luminance.reserveCapacity(256)
        for index in stride(from: 0, to: pixels.count, by: 4) {
            let red = Double(pixels[index]) * 0.299
            let green = Double(pixels[index + 1]) * 0.587
            let blue = Double(pixels[index + 2]) * 0.114
            luminance.append((red + green + blue) / 255.0)
        }
        let mean = luminance.reduce(0, +) / Double(luminance.count)
        return luminance.map { $0 - mean }
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard !busy, !awaitingNextPage, !automaticCapturePaused, session.isRunning,
              let buffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        let width = CVPixelBufferGetWidth(buffer), height = CVPixelBufferGetHeight(buffer)
        if width > 0, height > 0 {
            let aspect = CGFloat(width) / CGFloat(height)
            if abs(aspect - lastFrameAspect) > 0.001 {
                lastFrameAspect = aspect
                resetTracking()
                DispatchQueue.main.async { self.frameAspect = aspect }
            }
        }
        let now = ProcessInfo.processInfo.systemUptime
        guard now - lastDetectionAt >= 0.10 else { return }
        if lastDetectionAt > 0, now - lastDetectionAt > 0.45 { resetTracking() }
        lastDetectionAt = now
        latestSignature = frameSignature(buffer)
        var found = centerDocument(VNImageRequestHandler(cvPixelBuffer: buffer), confidence: 0.8)
        if let points = found, UserDefaults.standard.bool(forKey: "book") {
            let input = CIImage(cvPixelBuffer: buffer)
            let factor = min(1, 960 / max(input.extent.width, input.extent.height))
            let frame = input.transformed(by: CGAffineTransform(scaleX: factor, y: factor))
            if let cg = ciContext.createCGImage(frame, from: frame.extent) {
                found = trimAtGutter(points, in: cg).quad
            }
        }
        guard let found, found.count == 4, found.allSatisfy({
            $0.x.isFinite && $0.y.isFinite && (0...1).contains($0.x) && (0...1).contains($0.y)
        }) else {
            if requirePageChange {
                if missingSince == nil { missingSince = now }
                if let since = missingSince, now - since >= 0.45 { requirePageChange = false }
                changeSince = nil
            }
            resetTracking()
            lastDetectionAt = now
            DispatchQueue.main.async { if self.guide != nil { self.guide = nil } }
            return
        }
        // Compare against a fixed anchor, not the previous frame: slow drift is motion too.
        let still = anchor.count == 4 && zip(found, anchor).allSatisfy {
            hypot($0.x - $1.x, $0.y - $1.y) < 0.018
        }
        if still {
            smoothed = zip(smoothed, found).map { pair in
                CGPoint(x: pair.0.x * 0.65 + pair.1.x * 0.35,
                        y: pair.0.y * 0.65 + pair.1.y * 0.35)
            }
        } else {
            anchor = found
            smoothed = found
            stableSince = now
            focusedForAnchor = false
        }
        // Require a complete page with a small margin before automatic capture.
        let inside = found.allSatisfy {
            $0.x > 0.008 && $0.x < 0.992 && $0.y > 0.008 && $0.y < 0.992
        }
        let hold: TimeInterval = UserDefaults.standard.bool(forKey: "highQualityScan") ? 1.1 : 0.65
        let elapsed = now - (stableSince ?? now)
        let active = autoEnabled && focusedForAnchor && inside && !requirePageChange && Date() > readyAt
        let progress = active ? min(1.0, max(0.0, elapsed/hold)) : 0
        let overlay = CaptureGuide(points: smoothed, progress: CGFloat(progress), movePage: requirePageChange, inside: inside)
        DispatchQueue.main.async { if self.guide != overlay { self.guide = overlay } }
        missingSince = nil
        if requirePageChange {
            let changed: Bool
            if !capturedSignature.isEmpty, capturedSignature.count == latestSignature.count {
                let delta = zip(capturedSignature, latestSignature).reduce(0.0) { sum, pair in
                    sum + abs(pair.0 - pair.1)
                } / Double(capturedSignature.count)
                changed = delta > 0.065
            } else {
                changed = false
            }
            if changed {
                if changeSince == nil { changeSince = now }
                if let since = changeSince, now - since >= 0.35 {
                    requirePageChange = false
                    resetTracking()
                }
            } else { changeSince = nil }
            return
        }
        guard autoEnabled, Date() > readyAt, let since = stableSince else { return }
        if !focusedForAnchor, now - since >= 0.25 {
            focusedForAnchor = true
            focus(on: found)
            stableSince = now
            return
        }
        guard focusedForAnchor, inside, now - since >= hold,
              let device = (session.inputs.first as? AVCaptureDeviceInput)?.device,
              !device.isAdjustingFocus, !device.isAdjustingExposure else { return }
        capture()
    }

    private var manualFocusUntil = Date.distantPast

    /// Фокус по касанию. point — доли кадра на портретном экране.
    func focus(at point: CGPoint) {
        queue.async {
            self.manualFocusUntil = Date().addingTimeInterval(5)
            self.resetTracking()
            self.apply(focus: point)
        }
    }

    private func apply(focus point: CGPoint) {
        guard let device = (session.inputs.first as? AVCaptureDeviceInput)?.device,
              (try? device.lockForConfiguration()) != nil else { return }
        // координаты камеры повёрнуты на 90° относительно портретного экрана
        let target = CGPoint(x: point.y, y: 1 - point.x)
        if device.isFocusPointOfInterestSupported && device.isFocusModeSupported(.continuousAutoFocus) {
            device.focusPointOfInterest = target
            device.focusMode = .continuousAutoFocus
        }
        if device.isExposurePointOfInterestSupported && device.isExposureModeSupported(.continuousAutoExposure) {
            device.exposurePointOfInterest = target
            device.exposureMode = .continuousAutoExposure
        }
        device.unlockForConfiguration()
    }

    // фокус чуть дальше середины листа, чтобы дальние строки не мылились
    private func focus(on quad: [CGPoint]) {
        guard Date() > manualFocusUntil else { return }
        let x = quad.map { $0.x }.reduce(0, +) / 4
        let top = (quad[0].y + quad[1].y) / 2, bottom = (quad[2].y + quad[3].y) / 2
        apply(focus: CGPoint(x: x, y: top + (bottom - top) * 0.4))
    }

    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        let id = photo.resolvedSettings.uniqueID
        let image = photo.fileDataRepresentation().flatMap { UIImage(data: $0) }
        queue.async {
            guard self.pendingPhotoID == id else { return }
            self.pendingPhotoID = nil
            let quality = self.captureHighQuality
            self.busy = false
            guard !self.awaitingNextPage else { return }
            self.resetTracking()
            if let image, error == nil {
                self.awaitingNextPage = true
                DispatchQueue.main.async { self.onPhoto?(image, quality) }
            } else {
                self.readyAt = Date().addingTimeInterval(0.7)
            }
        }
    }
}

final class PreviewView: UIView {
    override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }

    func alignPortrait() {
        guard let preview = layer as? AVCaptureVideoPreviewLayer,
              let connection = preview.connection,
              connection.isVideoRotationAngleSupported(90),
              connection.videoRotationAngle != 90 else { return }
        connection.videoRotationAngle = 90
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        alignPortrait()
    }
}

struct Preview: UIViewRepresentable {
    let session: AVCaptureSession
    func makeUIView(context: Context) -> PreviewView {
        let v = PreviewView()
        if let layer = v.layer as? AVCaptureVideoPreviewLayer {
            layer.session = session
            layer.videoGravity = .resizeAspect
        }
        v.alignPortrait()
        return v
    }
    func updateUIView(_ v: PreviewView, context: Context) {
        v.alignPortrait()
    }
}

struct Quad: Shape {
    var points: [CGPoint]
    typealias Corner = AnimatablePair<CGFloat, CGFloat>
    typealias Edge = AnimatablePair<Corner, Corner>
    var animatableData: AnimatablePair<Edge, Edge> {
        get {
            func point(_ i: Int) -> Corner { Corner(points[i].x, points[i].y) }
            return AnimatablePair(Edge(point(0), point(1)), Edge(point(2), point(3)))
        }
        set {
            points = [newValue.first.first, newValue.first.second, newValue.second.first, newValue.second.second]
                .map { CGPoint(x: $0.first, y: $0.second) }
        }
    }
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.addLines(points.map { CGPoint(x: $0.x * rect.width, y: $0.y * rect.height) })
        p.closeSubpath()
        return p
    }
}

// Черновик: каждая принятая страница сразу пишется на диск и переживает вылет
let draftDir = docs.appendingPathComponent("draft", isDirectory: true)

func draftPages() -> [URL] {
    let all = (try? FileManager.default.contentsOfDirectory(at: draftDir, includingPropertiesForKeys: nil)) ?? []
    let images = all.filter { $0.pathExtension.lowercased() == "jpg" }
        .sorted { fileDate($0, .creationDateKey) < fileDate($1, .creationDateKey) }
    let manifest = draftDir.appendingPathComponent("order.json")
    guard let data = try? Data(contentsOf: manifest), let names = try? JSONDecoder().decode([String].self, from: data) else { return images }
    let byName = Dictionary(uniqueKeysWithValues: images.map { ($0.lastPathComponent, $0) })
    var seen = Set<String>()
    let ordered = names.compactMap { name -> URL? in
        guard seen.insert(name).inserted else { return nil }
        return byName[name]
    }
    return ordered + images.filter { !seen.contains($0.lastPathComponent) }
}

func persistDraftOrder(_ pages: [URL]) {
    if let data = try? JSONEncoder().encode(pages.map(\.lastPathComponent)) {
        try? data.write(to: draftDir.appendingPathComponent("order.json"), options: .atomic)
    }
}

func clearDraft() { try? FileManager.default.removeItem(at: draftDir) }

struct ScanFlow: View {
    let saved: (URL) -> Void
    @Environment(\.dismiss) private var dismiss
    @StateObject private var camera = CameraModel()
    @State private var pages: [URL] = draftPages()
    @State private var current: Page?
    @State private var picked: PhotosPickerItem?
    @State private var showCapturePhotos = false
    @State private var failed = false
    @State private var confirmExit = false
    @State private var confirmIDPair = false
    @State private var deleteEntireDraftConfirmation = false
    @State private var busy = false
    @State private var status = AppLanguage.text("working")
    @AppStorage("book") private var book = false
    @AppStorage("splitBookSpread") private var splitBookSpread = false
    @AppStorage("highQualityScan") private var highQualityScan = false
    @AppStorage("batchCapture") private var batchCapture = true
    @AppStorage("scanPreset") private var scanPreset = 0
    @State private var showModeDial = false
    @GestureState private var modeGestureTracking = false
    @State private var modeHoldActive = false
    @State private var heldModeIndex = 0
    @State private var heldDialRotation: CGFloat?
    @State private var suppressModeTapUntil = Date.distantPast

    @State private var draftStripVisible = true
    @State private var editingDraft: URL?
    @State private var replaceDraftOriginal = false
    @State private var draftDeleteConfirmation = false
    @State private var draftRevision = 0

    private var captureMode: ScanCaptureMode {
        if highQualityScan { return .highQuality }
        if book { return .book }
        let mode = ScanCaptureMode(rawValue: scanPreset) ?? .document
        return mode == .book || mode == .highQuality ? .document : mode
    }
    private var captureModeBinding: Binding<ScanCaptureMode> {
        Binding(get: { captureMode }, set: { mode in
            scanPreset = mode.rawValue
            book = mode == .book
            highQualityScan = mode == .highQuality
            if mode == .highQuality {
                camera.setZoom(1) // Full main-camera field of view; no digital zoom for HQ by default.
            }
            camera.resetForModeChange()
        })
    }

    private func pageBinding(fallback page: Page) -> Binding<Page> {
        Binding(
            get: { current ?? page },
            set: { current = $0 }
        )
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if let page = current {
                Editor(page: pageBinding(fallback: page),
                       count: editingDraft.flatMap { pages.firstIndex(of: $0) }.map { $0 + 1 } ?? pages.count + 1,
                       retake: { current = nil; camera.start() },
                       next: { Task { if await keep() { camera.start() } } },
                       save: { Task { if await keep() { await requestPDFSave() } } },
                       close: { confirmExit = true },
                       deletePage: { draftDeleteConfirmation = true },
                       reviewStrip: AnyView(reviewPagesStrip),
                       pagePosition: reviewPosition,
                       totalPages: reviewTotal)
            } else {
                cameraScreen
            }
        }
        .disabled(busy)
        .overlay {
            if busy {
                ProgressView(status)
                    .padding()
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
            }
        }
        .onAppear {
            camera.onPhoto = { image, quality in process(image, capturedHighQuality: quality, fromCamera: true) }
            camera.start()
        }
        .onDisappear { camera.setModeDialVisible(false); camera.stop() }
        .onChange(of: showModeDial) { _, visible in camera.setModeDialVisible(visible || showCapturePhotos) }
        .photosPicker(isPresented: $showCapturePhotos, selection: $picked, matching: .images)
        .onChange(of: showCapturePhotos) { _, visible in
            camera.setModeDialVisible(visible || showModeDial)
        }
        .onChange(of: modeGestureTracking) { _, tracking in
            // Also clean up when iOS cancels a gesture (e.g. an interruption).
            if !tracking && modeHoldActive {
                modeHoldActive = false
                heldDialRotation = nil
                showModeDial = false
                suppressModeTapUntil = Date().addingTimeInterval(0.4)
            }
        }
        .onChange(of: picked) { _, item in
            guard let item else { return }
            Task { @MainActor in
                if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) {
                    process(image)
                }
                picked = nil
            }
        }
        .alert(AppLanguage.text("save.failed"), isPresented: $failed) {
            Button(AppLanguage.text("alert.ok")) { if current == nil { camera.start() } }
        }
        .alert(AppLanguage.text("delete.page.center"), isPresented: $draftDeleteConfirmation) {
            Button(AppLanguage.text("cancel"), role: .cancel) {}
            Button(AppLanguage.text("yes"), role: .destructive) { deleteDraftPage() }
        }
        .alert(AppLanguage.text("id.pair.title"), isPresented: $confirmIDPair) {
            Button(AppLanguage.text("id.pair.one")) { Task { await savePDF(pairedID: true) } }
            Button(AppLanguage.text("id.pair.separate")) { Task { await savePDF() } }
            Button(AppLanguage.text("cancel"), role: .cancel) { if current == nil { camera.start() } }
        } message: { Text(AppLanguage.text("id.pair.note")) }
        .alert(AppLanguage.text("exit.unsaved"), isPresented: $confirmExit) {
            Button(AppLanguage.text("leave.draft")) {
                Task { @MainActor in if await keep() { dismiss() } }
            }
            Button(AppLanguage.text("delete.draft"), role: .destructive) {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { deleteEntireDraftConfirmation = true }
            }
            Button(AppLanguage.text("cancel"), role: .cancel) {}
        }
        .alert(AppLanguage.text("delete.draft.center"), isPresented: $deleteEntireDraftConfirmation) {
            Button(AppLanguage.text("cancel"), role: .cancel) {}
            Button(AppLanguage.text("yes"), role: .destructive) { clearDraft(); dismiss() }
        }
    }

    var cameraScreen: some View {
        VStack {
            HStack {
                Button { if pages.isEmpty { dismiss() } else { confirmExit = true } } label: { Image(systemName: "xmark") }
                    .accessibilityIdentifier("close-camera")
                Spacer()
                Button(camera.auto ? AppLanguage.text("camera.mode.auto") : AppLanguage.text("camera.mode.manual")) { camera.auto.toggle() }
                Spacer()
                Menu {
                    Picker(AppLanguage.text("flash"), selection: $camera.flash) {
                        Text(AppLanguage.text("flash.off")).tag(0)
                        Text(AppLanguage.text("flash.on")).tag(1)
                        Text(AppLanguage.text("flash.auto")).tag(2)
                    }
                } label: {
                    Image(systemName: ["bolt.slash", "bolt.fill", "bolt.badge.a"][min(max(camera.flash, 0), 2)])
                        .frame(width: 44, height: 44)
                }
            }
            .font(.title3)
            .padding()
            Spacer()
            Preview(session: camera.session)
                .aspectRatio(camera.frameAspect, contentMode: .fit)
                .overlay { Image(systemName: "plus").foregroundStyle(.white.opacity(0.7)) }
                .overlay {
                    GeometryReader { geo in
                        Color.clear
                            .contentShape(Rectangle())
                            .gesture(SpatialTapGesture().onEnded { tap in
                                camera.focus(at: CGPoint(x: tap.location.x / max(1, geo.size.width),
                                                         y: tap.location.y / max(1, geo.size.height)))
                            })
                    }
                }
                #if targetEnvironment(simulator)
                .overlay { Label("Симулятор · без камеры", systemImage: "camera.fill").foregroundStyle(.secondary) }
                #else
                .overlay { CameraGuide(guide: camera.guide, auto: camera.auto) }
                #endif
            if camera.denied {
                Text(AppLanguage.text("camera.permission")).font(.footnote)
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    Link(AppLanguage.text("settings"), destination: url)
                }
            }
            if !pages.isEmpty {
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) { draftStripVisible.toggle() }
                } label: {
                    HStack(spacing: 6) {
                        Text(String(format: AppLanguage.text("page.count"), pages.count))
                        Image(systemName: draftStripVisible ? "chevron.down" : "chevron.up")
                    }.font(.caption.weight(.semibold))
                }
                if draftStripVisible { draftStrip }
            }
            focalLengthControl
            captureModeSelector
            Button {
                batchCapture.toggle()
                UISelectionFeedbackGenerator().selectionChanged()
            } label: {
                Label(AppLanguage.text(batchCapture ? "scan.batch" : "scan.single"),
                      systemImage: batchCapture ? "square.stack" : "doc")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(batchCapture ? Color.cyan : Color.white)
                    .padding(.vertical, 6)
                    .padding(.horizontal, 12)
                    .background(.white.opacity(0.10), in: Capsule())
            }
            .buttonStyle(.plain)
            HStack(alignment: .center) {
                Button {
                    camera.setModeDialVisible(true)
                    showCapturePhotos = true
                } label: {
                    Image(systemName: "photo.on.rectangle")
                        .font(.system(size: 24, weight: .medium))
                        .frame(width: 68, height: 68)
                }
                .accessibilityLabel(AppLanguage.text("from.photos"))
                Spacer()
                Button { camera.shoot() } label: {
                    ZStack {
                        Circle().stroke(.white, lineWidth: 3).frame(width: 76, height: 76)
                        Circle().fill(.white).frame(width: 62, height: 62)
                    }
                    .frame(width: 84, height: 84)
                }
                .buttonStyle(ShutterPress())
                .accessibilityLabel(AppLanguage.text("scan"))
                Spacer()
                Button {
                    if let last = pages.last { openDraft(last) }
                } label: {
                    VStack(spacing: 4) {
                        ZStack(alignment: .bottomTrailing) {
                            if let last = pages.last {
                                DraftThumbnail(url: last)
                                    .id("\(last.path)-\(draftRevision)")
                                    .frame(width: 40, height: 50)
                                    .clipShape(RoundedRectangle(cornerRadius: 5))
                            } else {
                                RoundedRectangle(cornerRadius: 5)
                                    .strokeBorder(.white.opacity(0.35), lineWidth: 1)
                                    .frame(width: 40, height: 50)
                                    .overlay { Image(systemName: "doc").foregroundStyle(.secondary) }
                            }
                            if !pages.isEmpty {
                                Text("\(pages.count)")
                                    .font(.caption2.weight(.bold))
                                    .padding(4)
                                    .background(Color.cyan, in: Capsule())
                                    .foregroundStyle(.black)
                                    .offset(x: 7, y: 4)
                            }
                        }
                        Text(AppLanguage.text("review.save"))
                            .font(.caption2)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                    .frame(width: 68, height: 72)
                }
                .disabled(pages.isEmpty)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 12)
        }
        .overlay {
            if showModeDial {
                ZStack(alignment: .bottom) {
                    Color.black.opacity(0.12).contentShape(Rectangle())
                        .onTapGesture { withAnimation { showModeDial = false } }
                    ScanModeDial(selection: captureModeBinding, heldRotation: heldDialRotation, close: { withAnimation { showModeDial = false } })
                        .padding(.horizontal, 8)
                        .padding(.bottom, 152)
                }
                .allowsHitTesting(!modeHoldActive)
                .transition(.opacity)
            }
        }
    }

    private var captureModeSelector: some View {
        ScrollView(.horizontal, showsIndicators: false) {
        HStack(spacing: 8) {
            ForEach(ScanCaptureMode.allCases, id: \.rawValue) { mode in
                Button {
                    captureModeBinding.wrappedValue = mode
                    UISelectionFeedbackGenerator().selectionChanged()
                } label: {
                    Text(mode.shortTitle)
                        .font(.subheadline.weight(captureMode == mode ? .semibold : .regular))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .foregroundStyle(captureMode == mode ? Color.black : Color.white)
                        .padding(.horizontal, 12)
                        .frame(minHeight: 38)
                        .background(captureMode == mode ? Color.cyan : Color.clear, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(captureMode == mode ? .isSelected : [])
            }
        }
        .padding(.horizontal, 12)
        }
    }

    private var focalLengthControl: some View {
        let scale = camera.lens
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 5) {
                ForEach(scale.stops.filter { $0 < 1 }, id: \.self) { value in
                    zoomButton(value, title: String(format: "%.1f×", Double(value)))
                }
                zoomButton(1, title: "1×", mm: scale.mainMM)
                ForEach(scale.focalLengths, id: \.self) { mm in
                    zoomButton(CGFloat(mm)/CGFloat(scale.mainMM), title: "\(mm)", mm: mm)
                }
                ForEach(scale.stops.filter { $0 > 1 }, id: \.self) { value in
                    zoomButton(value, title: String(format: value == value.rounded() ? "%.0f×" : "%.1f×", Double(value)))
                }
            }.padding(.horizontal, 12)
        }
        .scrollBounceBehavior(.basedOnSize)
        .defaultScrollAnchor(.center)
        .frame(height: 46)
    }

    private func zoomButton(_ value: CGFloat, title: String, mm: Int? = nil) -> some View {
        let selected = abs(camera.zoom-value) < 0.012
        return Button {
            let mmStops = [1.0 as CGFloat] + camera.lens.focalLengths.filter { $0 > camera.lens.mainMM }.map { CGFloat($0)/CGFloat(camera.lens.mainMM) }
            if value == 1, let index = mmStops.firstIndex(where: { abs($0 - camera.zoom) < 0.012 }) {
                camera.setZoom(mmStops[(index + 1) % mmStops.count])
            } else { camera.setZoom(value) }
            UISelectionFeedbackGenerator().selectionChanged()
        } label: {
            VStack(spacing: 1) {
                Text(title).font(.subheadline.bold().monospacedDigit())
                if let mm {
                    Text(value == 1 ? "\(mm) mm" : "mm").font(.caption2.monospacedDigit())
                }
            }
            .foregroundStyle(selected ? Color.black : Color.white)
            .frame(width: value == 1 ? 56 : 46, height: 44)
            .background(selected ? Color.cyan : Color.white.opacity(0.12), in: Capsule())
        }
        .accessibilityLabel(mm.map { AppLanguage.format("focal.current",$0) } ?? title)
        .accessibilityIdentifier("lens-" + title)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var draftStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(spacing: 12) {
                ForEach(Array(pages.enumerated()), id: \.element) { index, url in
                    Button { openDraft(url) } label: {
                        VStack(spacing: 3) {
                            DraftThumbnail(url: url).id("\(url.path)-\(draftRevision)").frame(width: 46, height: 62)
                                .clipShape(RoundedRectangle(cornerRadius: 4))
                            Text("\(index + 1)").font(.caption2)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }.padding(.horizontal, 16)
        }.frame(height: 80)
    }

    private var captureToolbar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 18) {
                captureTool(AppLanguage.text("crop.page"), "crop.rotate") {
                    if let last = pages.last { openDraft(last) }
                }.disabled(pages.isEmpty)
                captureTool(AppLanguage.text("rotate"), "rotate.right") { Task { await rotateLastDraft() } }
                    .disabled(pages.isEmpty)
                captureTool(AppLanguage.text("rotate.left"), "rotate.left") { Task { await rotateLastDraft(clockwise: false) } }
                    .disabled(pages.isEmpty)
                captureTool(AppLanguage.text("delete"), "trash") { draftDeleteConfirmation = true }
                    .foregroundStyle(.red).disabled(pages.isEmpty)
            }.padding(.horizontal, 16).padding(.vertical, 10)
        }.background(.ultraThinMaterial)
    }

    private func captureTool(_ title: String, _ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 5) {
                Image(systemName: symbol).font(.system(size: 18, weight: .medium))
                .foregroundStyle(Color.cyan)
                .frame(width: 44, height: 34).background(.thinMaterial, in: RoundedRectangle(cornerRadius: 12))
                Text(title).font(.caption2)
            }.frame(minWidth: 64, minHeight: 44)
        }.buttonStyle(.plain)
    }

    private func openDraft(_ url: URL) {
        Task { @MainActor in await loadDraft(url) }
    }

    @MainActor
    private func loadDraft(_ url: URL) async {
        guard !busy, pages.contains(url) else { return }
        camera.stop()
        busy = true
        defer { busy = false }
        let mode = book
        guard let editable = await runInBackground({ DraftPageStore.load(url, defaultBook: mode) }) else {
            failed = true
            if current == nil { camera.start() }
            return
        }
        editingDraft = url
        replaceDraftOriginal = false
        current = editable
    }

    @MainActor
    private func selectReviewPage(_ url: URL) async {
        guard !busy, url != editingDraft, pages.contains(url) else { return }
        // Save before switching, but never show/restart the camera in between pages.
        guard await keep(clearCurrent: false) else { return }
        await loadDraft(url)
    }

    private var reviewTotal: Int { pages.count + (editingDraft == nil && current != nil ? 1 : 0) }
    private var reviewPosition: Int {
        if let editingDraft, let index = pages.firstIndex(of: editingDraft) { return index + 1 }
        return pages.count + 1
    }

    private var reviewPagesStrip: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 12) {
                    ForEach(Array(pages.enumerated()), id: \.element) { index, url in
                        Button {
                            Task { @MainActor in await selectReviewPage(url) }
                        } label: {
                            VStack(spacing: 4) {
                                DraftThumbnail(url: url).id("\(url.path)-\(draftRevision)")
                                    .frame(width: 58, height: 78)
                                    .padding(3)
                                    .background(editingDraft == url ? Color.cyan.opacity(0.15) : Color.clear)
                                    .overlay(RoundedRectangle(cornerRadius: 5).stroke(editingDraft == url ? Color.cyan : Color.secondary.opacity(0.3), lineWidth: editingDraft == url ? 2 : 1))
                                Text("\(index + 1)").font(.caption2.monospacedDigit())
                            }
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(AppLanguage.format("page.number", index + 1))
                        .accessibilityAddTraits(editingDraft == url ? .isSelected : [])
                        .id(url.path)
                    }
                    if editingDraft == nil, let current {
                        VStack(spacing: 4) {
                            Image(uiImage: current.image).resizable().scaledToFit()
                                .frame(width: 58, height: 78).padding(3)
                                .overlay(RoundedRectangle(cornerRadius: 5).stroke(Color.cyan, lineWidth: 2))
                            Text("\(pages.count + 1)").font(.caption2.monospacedDigit())
                        }.id("new-capture")
                    }
                }.padding(.horizontal, 16).padding(.vertical, 5)
            }
            .frame(height: 108)
            .onAppear {
                proxy.scrollTo(editingDraft?.path ?? "new-capture", anchor: .center)
            }
            .onChange(of: editingDraft) { _, selected in
                withAnimation(.easeOut(duration: 0.2)) { proxy.scrollTo(selected?.path ?? "new-capture", anchor: .center) }
            }
        }
    }

    @MainActor
    private func rotateLastDraft(clockwise: Bool = true) async {
        guard !busy, let url = pages.last else { return }
        busy = true
        camera.stop()
        defer { busy = false; camera.start() }
        let mode = book
        let ok = await runInBackground { () -> Bool in
            guard var page = DraftPageStore.load(url, defaultBook: mode) else { return false }
            page.turns = (page.turns + (clockwise ? 1 : 3)) % 4
            return DraftPageStore.save(page, to: url)
        }
        if !ok { failed = true }
        draftRevision &+= 1
    }

    private func deleteDraftPage() {
        let wasReviewing = current != nil
        let target = editingDraft ?? (current == nil ? pages.last : nil)
        var removedIndex = pages.count
        if let target {
            removedIndex = pages.firstIndex(of: target) ?? pages.count
            do { try FileManager.default.removeItem(at: target) }
            catch { failed = true; return }
            DraftPageStore.removeSidecars(target)
            pages.removeAll { $0 == target }
            persistDraftOrder(pages)
        }
        if wasReviewing, !pages.isEmpty {
            let neighbor = pages[min(removedIndex, pages.count - 1)]
            Task { @MainActor in await loadDraft(neighbor) }
        } else {
            current = nil
            editingDraft = nil
            camera.start()
        }
    }

    func process(_ image: UIImage, capturedHighQuality: Bool? = nil, fromCamera: Bool = false) {
        guard !busy, current == nil else { return }
        showModeDial = false
        if editingDraft != nil { replaceDraftOriginal = true }
        busy = true
        camera.stop()
        let preset = captureMode
        let spread = preset == .book && splitBookSpread && editingDraft == nil
        if spread {
            Task { @MainActor in
                await captureBookSpread(image, zoom: fromCamera ? camera.zoom : 1)
            }
            return
        }
        Task { @MainActor in
            var page = await runInBackground { Page(image) }
            if editingDraft == nil {
                switch preset {
                case .receipt: page.filter = .gray
                case .card, .idCard: page.filter = .original; page.sharpen = false
                case .board: page.filter = .document; page.contrast = 1.12
                default: break
                }
            }
            page.zoom = fromCamera ? camera.zoom : 1
            if let capturedHighQuality { page.highQuality = capturedHighQuality }
            current = page
            busy = false
            if fromCamera && batchCapture && editingDraft == nil {
                if await keep() {
                    UINotificationFeedbackGenerator().notificationOccurred(.success)
                    camera.start(requireNewPage: true)
                }
            }
        }
    }

    @MainActor
    private func captureBookSpread(_ image: UIImage, zoom: CGFloat) async {
        let leftURL = draftDir.appendingPathComponent("\(UUID().uuidString).jpg")
        let rightURL = draftDir.appendingPathComponent("\(UUID().uuidString).jpg")
        let ok = await runInBackground {
            let original = upright(image)
            // Keep the whole frame across both halves. Each side retains the full
            // source so the user can move the gutter or other boundaries later.
            let frame = [CGPoint(x: 0, y: 0), CGPoint(x: 1, y: 0),
                         CGPoint(x: 1, y: 1), CGPoint(x: 0, y: 1)]
            let gutter = original.cgImage.flatMap { detectedGutter(frame, in: $0, centered: true) }
            let top = gutter?.top ?? CGPoint(x: 0.5, y: 0)
            let bottom = gutter?.bottom ?? CGPoint(x: 0.5, y: 1)
            var left = Page(existing: original)
            left.quad = [frame[0], top, bottom, frame[3]]
            left.curved = true
            left.flattenLines = true
            left.sharpen = true
            left.filter = ScanFilter(rawValue: UserDefaults.standard.integer(forKey: "filter")) ?? .document
            left.zoom = zoom
            var right = left
            right.quad = [top, frame[1], frame[2], bottom]
            let savedLeft = DraftPageStore.save(left, to: leftURL)
            let savedRight = savedLeft && DraftPageStore.save(right, to: rightURL)
            if !savedRight {
                for url in [leftURL, rightURL] {
                    try? FileManager.default.removeItem(at: url)
                    DraftPageStore.removeSidecars(url)
                }
            }
            return savedRight
        }
        busy = false
        guard ok else {
            failed = true
            camera.start()
            return
        }
        pages.append(contentsOf: [leftURL, rightURL])
        persistDraftOrder(pages)
        draftRevision &+= 1
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        // Review both pages instead of auto-accepting a potentially misplaced gutter.
        await loadDraft(leftURL)
    }

    @MainActor
    func keep(clearCurrent: Bool = true) async -> Bool {
        guard let page = current else { return true }
        guard !busy else { return false }
        busy = true
        defer { busy = false }
        let url = editingDraft ?? draftDir.appendingPathComponent("\(UUID().uuidString).jpg")
        let replacingOriginal = replaceDraftOriginal
        let ok = await runInBackground { DraftPageStore.save(page, to: url, replacingOriginal: replacingOriginal) }
        if ok {
            if !pages.contains(url) { pages.append(url) }
            persistDraftOrder(pages)
            draftRevision &+= 1
            replaceDraftOriginal = false
            if clearCurrent {
                editingDraft = nil
                current = nil
            } else {
                editingDraft = url
            }
        } else {
            failed = true
        }
        return ok
    }

    @MainActor
    private func requestPDFSave() async {
        if captureMode == .idCard && pages.count == 2 {
            confirmIDPair = true
        } else {
            await savePDF()
        }
    }

    @MainActor
    func savePDF(pairedID: Bool = false) async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        let sources = pages
        let destination = freeURL("\(AppLanguage.text("f.scan")) \(stamp())")
        let total = sources.count
        status = AppLanguage.text("saving")
        UIApplication.shared.isIdleTimerDisabled = true // экран не гаснет посреди сохранения
        defer {
            UIApplication.shared.isIdleTimerDisabled = false
            status = AppLanguage.text("working")
        }
        let report: (Int) -> Void = { page in
            DispatchQueue.main.async {
                if busy { status = AppLanguage.format("progress", page, total) }
            }
        }
        let searchable = PDFFileBuilder.searchableOnSave
        let count = await runInBackground {
            if pairedID {
                return (try? PDFFileBuilder.writeIDPair(imageURLs: sources, to: destination, searchable: searchable)) ?? 0
            }
            return (try? PDFFileBuilder.write(imageURLs: sources, to: destination, searchable: searchable, progress: report)) ?? 0
        }
        let expectedPages = pairedID ? 1 : sources.count
        let readable = await runInBackground {
            guard let pdf = PDFDocument(url: destination), !pdf.isLocked, pdf.pageCount == expectedPages else { return false }
            return (0..<expectedPages).allSatisfy { pdf.page(at: $0) != nil }
        }
        guard count == sources.count, count > 0, readable else {
            try? FileManager.default.removeItem(at: destination)
            failed = true
            return
        }
        let finalURL = await runInBackground { autoNamedScan(destination) }
        clearDraft()
        saved(finalURL)
        dismiss()
    }
}

struct Editor: View {
    @Binding var page: Page
    let count: Int
    let retake: () -> Void
    let next: () -> Void
    let save: () -> Void
    let close: () -> Void
    var existing = false
    var duplicatePage: (() -> Void)? = nil
    var deletePage: (() -> Void)? = nil
    var reviewStrip: AnyView? = nil
    var pagePosition: Int? = nil
    var totalPages: Int? = nil
    @State private var cropping = true
    @State private var adjusting = false
    @State private var cleaning = false
    @State private var brushWidth = 0.025
    @State private var adaptiveBrush = true
    @State private var brushPoints: [CGPoint] = []
    @State private var scanningEdges = false
    @State private var noEdges = false
    @State private var cleanupGroups: [Int] = []
    @State private var comparing = false
    @State private var result: UIImage?
    @State private var version = 0
    @State private var previewTask: Task<Void, Never>?
    @State private var dragStart: [CGPoint]?

    private var curvedBinding: Binding<Bool> {
        Binding(
            get: { page.curved },
            set: { isCurved in
                page.curved = isCurved
                UserDefaults.standard.set(isCurved, forKey: "book")
                cropping = true
                if !isCurved {
                    page.bends = [CGPoint](repeating: .zero, count: 4)
                }
            }
        )
    }

    private var pageEditIdentity: ObjectIdentifier { ObjectIdentifier(page.image) }

    var body: some View {
        VStack {
            HStack {
                Button(action: close) { Image(systemName: "house") }
                Spacer()
                if let pagePosition, let totalPages {
                    Text(AppLanguage.format("page.of", String(pagePosition), String(totalPages)))
                        .monospacedDigit()
                } else {
                    Text(String(format: AppLanguage.text("page.count"), count))
                }
                Spacer()
                if page.highQuality {
                    Text("HQ · \(Int(page.image.size.width * page.image.scale))×\(Int(page.image.size.height * page.image.scale))")
                        .font(.caption2.monospacedDigit()).foregroundStyle(.yellow)
                }
                Menu(page.filter.title) {
                    ForEach(ScanFilter.allCases, id: \.self) { option in
                        Button(option.title) {
                            page.filter = option
                            if !existing { UserDefaults.standard.set(option.rawValue, forKey: "filter") }
                            cropping = false
                            cleaning = false
                            refresh()
                        }
                    }
                }
            }
            .padding()
            Spacer()
            if cleaning {
                Image(uiImage: page.image)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .overlay { cleanupOverlay }
                    .padding(20)
            } else if cropping {
                Image(uiImage: page.image)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .overlay { handles }
                    .padding(20)
            } else if let result {
                Image(uiImage: comparing ? page.image : result).resizable().aspectRatio(contentMode: .fit).padding(20)
                    .overlay(alignment: .bottomTrailing) {
                        Label(studio("До","Before"), systemImage: "square.on.square")
                            .font(.caption.bold()).padding(9).background(.regularMaterial, in: Capsule())
                            .padding(12)
                    }
                    .contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance: 0).onChanged { _ in comparing = true }.onEnded { _ in comparing = false })
            } else {
                ProgressView()
            }
            Spacer()
            if let reviewStrip { reviewStrip }
            if cropping {
                Picker(AppLanguage.text("crop.shape"), selection: Binding(
                    get: { page.rectangularCrop },
                    set: { rectangular in
                        page.rectangularCrop = rectangular
                        page.curved = !rectangular
                        dragStart = nil
                        if rectangular { makeRectangle() }
                    })) {
                    Text(AppLanguage.text("crop.bend")).tag(false)
                    Text(AppLanguage.text("crop.rectangle")).tag(true)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)

            }
            if cleaning { cleanupPanel }
            if adjusting && !cropping && !cleaning {
                adjustmentPanel
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 18) {
                    if !existing { tool(AppLanguage.text("retake"), "camera", retake) }
                    tool(cropping ? AppLanguage.text("done") : AppLanguage.text("crop.page"), cropping ? "checkmark" : "crop") {
                        cleaning = false
                        cropping.toggle()
                        adjusting = false
                        refresh()
                    }
                    tool(AppLanguage.text("adjust.image"), "slider.horizontal.3") {
                        cleaning = false
                        cropping = false
                        adjusting.toggle()
                        refresh()
                    }
                    tool(AppLanguage.text("clean.page"), "eraser") {
                        cleaning.toggle()
                        cropping = false
                        adjusting = false
                        brushPoints = []
                        if !cleaning { refresh() }
                    }
                    tool(studio("Строки книги","Book lines"), page.flattenLines ? "text.alignleft" : "book.pages") {
                        page.flattenLines.toggle()
                        adjusting = false
                        cropping = false
                        cleaning = false
                        refresh()
                    }.background(page.flattenLines ? Color.cyan.opacity(0.20) : .clear, in: RoundedRectangle(cornerRadius: 12))
                    tool(AppLanguage.text("rotate"), "rotate.right") {
                        cleaning = false
                        page.turns += 1
                        cropping = false
                        refresh()
                    }
                    tool(AppLanguage.text("rotate.left"), "rotate.left") {
                        cleaning = false
                        page.turns = (page.turns + 3) % 4
                        cropping = false
                        refresh()
                    }
                    if let duplicatePage { tool(AppLanguage.text("duplicate"), "plus.square.on.square", duplicatePage) }
                    if let deletePage {
                        tool(AppLanguage.text("delete"), "trash", deletePage).foregroundStyle(.red)
                    }
                }.padding(.horizontal, 16).padding(.vertical, 10)
            }
            .background(.ultraThinMaterial)
            if cropping && page.bends.contains(where: { $0 != .zero }) {
                Button(AppLanguage.text("remove.curve")) { page.bends = [CGPoint](repeating: .zero, count: 4) }
            }
            HStack {
                Button(existing ? AppLanguage.text("cancel") : AppLanguage.text("continue"), action: existing ? close : next).buttonStyle(.bordered)
                Spacer()
                Button(existing ? AppLanguage.text("apply") : AppLanguage.text("save.pdf"), action: save).buttonStyle(.borderedProminent).foregroundStyle(.white)
            }
            .controlSize(.large)
            .padding()
        }
        .onDisappear {
            previewTask?.cancel()
            version += 1
            result = nil
        }
        .onChange(of: pageEditIdentity) { _, _ in
            previewTask?.cancel()
            version += 1
            result = nil
            dragStart = nil
            cleanupGroups = []
            noEdges = false
            comparing = false
            brushPoints = []
            cleaning = false
            if !cropping { refresh() }
        }
    }

    private var cleanupPanel: some View {
        VStack(spacing: 6) {
            HStack {
                Button {
                    scanningEdges = true
                    noEdges = false
                    let snapshot = page
                    let identity = pageEditIdentity
                    Task { @MainActor in
                        let groups = await runInBackground { MarginCleaner.find(snapshot) }
                        scanningEdges = false
                        guard identity == pageEditIdentity && cleaning else { return }
                        noEdges = groups.isEmpty
                        for strokes in groups {
                            cleanupGroups.append(strokes.count)
                            page.cleanupStrokes.append(contentsOf: strokes)
                        }
                    }
                } label: {
                    Label(studio("Очистить края","Clean edges"), systemImage: "wand.and.stars")
                }.buttonStyle(.bordered).disabled(scanningEdges)
                if scanningEdges { ProgressView() }
                Toggle(AppLanguage.text("clean.adaptive"), isOn: $adaptiveBrush).font(.caption)
            }.font(.subheadline)
            Text(noEdges ? studio("Объекты не найдены. Проведите кистью по полю.", "No objects detected. Brush the margin manually.") : studio("Проверьте края. Лишнее можно отменить по одному объекту.", "Check the edges. Undo one object at a time."))
                .font(.caption2).foregroundStyle(.secondary)
            HStack {
                Text(AppLanguage.text("clean.brush")).font(.caption)
                Slider(value: $brushWidth, in: 0.006...0.10)
            }
            HStack {
                Button(AppLanguage.text("clean.undo")) {
                    if !page.cleanupStrokes.isEmpty {
                        let n = cleanupGroups.popLast() ?? 1
                        page.cleanupStrokes.removeLast(min(n, page.cleanupStrokes.count))
                    }
                }
                .disabled(page.cleanupStrokes.isEmpty)
                Spacer()
                Button(AppLanguage.text("adjust.reset")) { page.cleanupStrokes.removeAll(); cleanupGroups = [] }
                    .disabled(page.cleanupStrokes.isEmpty)
                Spacer()
                Button(AppLanguage.text("done")) {
                    cleaning = false
                    refresh()
                }
            }.font(.subheadline)
        }.padding(.horizontal, 18)
    }

    private var cleanupOverlay: some View {
        GeometryReader { geo in
            Canvas { context, size in
                var strokes = page.cleanupStrokes
                if !brushPoints.isEmpty { strokes.append(CleanupStroke(points: brushPoints, width: brushWidth)) }
                for stroke in strokes {
                    guard let first = stroke.points.first else { continue }
                    let width = CGFloat(stroke.width) * min(size.width, size.height)
                    let origin = CGPoint(x: first.x * size.width, y: first.y * size.height)
                    var path = Path()
                    if stroke.points.count == 1 {
                        path.addEllipse(in: CGRect(x: origin.x - width / 2, y: origin.y - width / 2, width: width, height: width))
                        context.fill(path, with: .color(Color(uiColor: stroke.color)))
                    } else {
                        path.move(to: origin)
                        for point in stroke.points.dropFirst() {
                            path.addLine(to: CGPoint(x: point.x * size.width, y: point.y * size.height))
                        }
                        context.stroke(path, with: .color(Color(uiColor: stroke.color)), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
                    }
                }
            }
            .contentShape(Rectangle())
            .clipped()
            .gesture(DragGesture(minimumDistance: 0)
                .onChanged { value in
                    guard brushPoints.count < 3000 else { return }
                    let point = CGPoint(x: min(1, max(0, value.location.x / max(1, geo.size.width))),
                                        y: min(1, max(0, value.location.y / max(1, geo.size.height))))
                    if let last = brushPoints.last, hypot(last.x - point.x, last.y - point.y) < 0.001 { return }
                    brushPoints.append(point)
                }
                .onEnded { _ in
                    if !brushPoints.isEmpty {
                        let color = adaptiveBrush ? cleanupPaperColor(page.image, points: brushPoints, width: brushWidth) : nil
                        cleanupGroups.append(1)
                        page.cleanupStrokes.append(CleanupStroke(points: brushPoints, width: brushWidth, paperRGB: color))
                    }
                    brushPoints = []
                })
        }
    }

    private var adjustmentPanel: some View {
        VStack(spacing: 8) {
            HStack {
                ForEach(ScanFilter.allCases, id: \.self) { option in
                    Button {
                        page.filter = option
                        if !existing { UserDefaults.standard.set(option.rawValue, forKey: "filter") }
                        refresh()
                    } label: {
                        Text(option.title)
                            .font(.caption)
                            .lineLimit(1)
                            .minimumScaleFactor(0.65)
                            .padding(7)
                            .frame(maxWidth: .infinity)
                            .foregroundStyle(page.filter == option ? Color.black : Color.primary)
                            .background(page.filter == option ? Color.cyan : Color.clear, in: RoundedRectangle(cornerRadius: 8))
                    }
                    .buttonStyle(.plain)
                }
            }
            if page.filter != .original {
                HStack {
                    Text(studio("Бумага","Whiten")).font(.caption)
                    Slider(value: $page.whitening, in: 0...1, step: 0.02, onEditingChanged: { active in
                        if !active { refresh() }
                    })
                    Text(String(format: "%.0f%%", page.whitening * 100)).font(.caption.monospacedDigit()).frame(width: 42)
                }
            }
            HStack {
                Text(AppLanguage.text("adjust.brightness")).font(.caption)
                Slider(value: $page.brightness, in: -0.25...0.25, step: 0.01, onEditingChanged: { active in
                    if !active { refresh() }
                })
                Text(String(format: "%+.0f", page.brightness * 100)).font(.caption.monospacedDigit())
                    .frame(width: 36)
            }
            HStack {
                Text(AppLanguage.text("adjust.contrast")).font(.caption)
                Slider(value: $page.contrast, in: 0.7...1.5, step: 0.02, onEditingChanged: { active in
                    if !active { refresh() }
                })
                Text(String(format: "%.0f%%", page.contrast * 100)).font(.caption.monospacedDigit())
                    .frame(width: 42)
            }
            Button(AppLanguage.text("adjust.reset")) {
                page.brightness = 0
                page.whitening = 0.84
                page.contrast = 1
                refresh()
            }
            .font(.caption)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
    }

    var handles: some View {
        GeometryReader { geo in
            ZStack {
                Path { path in
                    for e in 0..<4 {
                        for n in 0...30 {
                            let p = page.edge(e, CGFloat(n) / 30)
                            let q = CGPoint(x: p.x * geo.size.width, y: p.y * geo.size.height)
                            if n == 0 { path.move(to: q) } else { path.addLine(to: q) }
                        }
                    }
                }
                .stroke(Color.cyan, lineWidth: 2)
                ForEach(0..<4, id: \.self) { e in
                    Capsule()
                        .fill(Color.white.opacity(0.7))
                        .frame(width: e % 2 == 0 ? 36 : 14, height: e % 2 == 0 ? 14 : 36)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                        .position(x: page.edge(e, 0.5).x * geo.size.width, y: page.edge(e, 0.5).y * geo.size.height)
                        .gesture(DragGesture(coordinateSpace: .named("crop"))
                            .onChanged { v in
                                if page.rectangularCrop {
                                    moveRectangleEdge(e, to: v.location, in: geo.size)
                                } else if page.curved {
                                    bendEdge(e, to: v.location, in: geo.size)
                                } else {
                                    moveEdge(e, by: v.translation, in: geo.size)
                                }
                            }
                            .onEnded { _ in dragStart = nil })
                }
                ForEach(0..<4, id: \.self) { i in
                    Circle()
                        .fill(Color.cyan.opacity(0.6))
                        .frame(width: 34, height: 34)
                        .position(x: page.quad[i].x * geo.size.width, y: page.quad[i].y * geo.size.height)
                        .gesture(DragGesture(coordinateSpace: .named("crop")).onChanged { v in
                            if page.rectangularCrop {
                                moveRectangleCorner(i, to: v.location, in: geo.size)
                            } else {
                                page.quad[i] = CGPoint(x: min(1, max(0, v.location.x / geo.size.width)),
                                                       y: min(1, max(0, v.location.y / geo.size.height)))
                            }
                        })
                }
            }
            .coordinateSpace(name: "crop")
        }
    }

    private func setRectangle(left: CGFloat, top: CGFloat, right: CGFloat, bottom: CGFloat) {
        page.quad = [CGPoint(x: left, y: top), CGPoint(x: right, y: top),
                     CGPoint(x: right, y: bottom), CGPoint(x: left, y: bottom)]
        page.bends = Array(repeating: .zero, count: 4)
        page.curved = false
    }

    private func makeRectangle() {
        let xs = page.quad.map(\.x), ys = page.quad.map(\.y)
        let left = min(0.98, max(0, xs.min() ?? 0))
        let top = min(0.98, max(0, ys.min() ?? 0))
        setRectangle(left: left, top: top, right: min(1, max(left + 0.02, xs.max() ?? 1)),
                     bottom: min(1, max(top + 0.02, ys.max() ?? 1)))
    }

    private func moveRectangleCorner(_ corner: Int, to point: CGPoint, in size: CGSize) {
        let q = page.quad
        var left = q[0].x, top = q[0].y, right = q[2].x, bottom = q[2].y
        let x = point.x / max(1, size.width), y = point.y / max(1, size.height)
        if corner == 0 || corner == 3 { left = max(0, min(right - 0.02, x)) }
        else { right = min(1, max(left + 0.02, x)) }
        if corner < 2 { top = max(0, min(bottom - 0.02, y)) }
        else { bottom = min(1, max(top + 0.02, y)) }
        setRectangle(left: left, top: top, right: right, bottom: bottom)
    }

    private func moveRectangleEdge(_ edge: Int, to point: CGPoint, in size: CGSize) {
        let q = page.quad
        var left = q[0].x, top = q[0].y, right = q[2].x, bottom = q[2].y
        let x = point.x / max(1, size.width), y = point.y / max(1, size.height)
        switch edge {
        case 0: top = max(0, min(bottom - 0.02, y))
        case 1: right = min(1, max(left + 0.02, x))
        case 2: bottom = min(1, max(top + 0.02, y))
        default: left = max(0, min(right - 0.02, x))
        }
        setRectangle(left: left, top: top, right: right, bottom: bottom)
    }

    /// Режим «Книга»: середина стороны тянется дугой, углы стоят на месте.
    func bendEdge(_ e: Int, to location: CGPoint, in size: CGSize) {
        let a = page.quad[Page.edges[e].0], b = page.quad[Page.edges[e].1]
        let x = min(1, max(0, location.x / max(1, size.width)))
        let y = min(1, max(0, location.y / max(1, size.height)))
        page.bends[e] = CGPoint(x: x - (a.x + b.x) / 2, y: y - (a.y + b.y) / 2)
    }

    /// Двигает всю сторону параллельно самой себе: оба угла сдвигаются по перпендикуляру.
    func moveEdge(_ e: Int, by translation: CGSize, in size: CGSize) {
        if dragStart == nil { dragStart = page.quad }
        guard let start = dragStart, size.width > 0, size.height > 0 else { return }
        let i = Page.edges[e].0, j = Page.edges[e].1
        let dx = (start[j].x - start[i].x) * size.width
        let dy = (start[j].y - start[i].y) * size.height
        let length = max(1, hypot(dx, dy))
        let nx = -dy / length, ny = dx / length
        let distance = translation.width * nx + translation.height * ny
        let step = CGPoint(x: nx / size.width, y: ny / size.height)
        // ограничиваем сдвиг так, чтобы оба угла остались на фото и линия не перекосилась
        var low = -CGFloat.greatestFiniteMagnitude, high = CGFloat.greatestFiniteMagnitude
        for p in [start[i], start[j]] {
            for (value, delta) in [(p.x, step.x), (p.y, step.y)] where abs(delta) > 0.000001 {
                let first = -value / delta, second = (1 - value) / delta
                low = max(low, min(first, second))
                high = min(high, max(first, second))
            }
        }
        let d = min(high, max(low, distance))
        for k in [i, j] {
            page.quad[k] = CGPoint(x: start[k].x + step.x * d, y: start[k].y + step.y * d)
        }
    }

    func tool(_ title: String, _ icon: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: icon).font(.title3).foregroundStyle(.cyan)
                    .frame(width: 44, height: 34).background(.thinMaterial, in: RoundedRectangle(cornerRadius: 12))
                Text(title).font(.caption).foregroundStyle(.primary)
            }
            .frame(minWidth: 64, minHeight: 44)
        }.accessibilityIdentifier("edit-" + icon)
    }

    func refresh() {
        previewTask?.cancel()
        version += 1
        comparing = false
        guard !cropping else { result = nil; return }
        let wanted = version, snapshot = page
        previewTask = Task { @MainActor in
            do { try await Task.sleep(nanoseconds: 100_000_000) } catch { return }
            guard !Task.isCancelled else { return }
            let image = await runDisposableImageWork { () -> UIImage in
                var preview = snapshot
                let pixels = max(snapshot.image.size.width * snapshot.image.scale,
                                 snapshot.image.size.height * snapshot.image.scale)
                if pixels > 1600,
                   let small = snapshot.image.preparingThumbnail(of: CGSize(width: 1600, height: 1600)) {
                    preview.image = small
                }
                return preview.render()
            }
            if !Task.isCancelled, wanted == version {
                withAnimation(.easeOut(duration: 0.16)) { result = image }
            }
        }
    }
}

// Logical folders preserve existing PDF URLs and never delete document files.
struct LibraryFolders: Codable {
    var names: [String] = []
    var membership: [String: String] = [:]
    static let key = "libraryFoldersV1"

    init() {}
    init(encoded: String) {
        self = (try? JSONDecoder().decode(Self.self, from: Data(encoded.utf8))) ?? Self()
    }
    var encoded: String {
        guard let data = try? JSONEncoder().encode(self) else { return "{}" }
        return String(decoding: data, as: UTF8.self)
    }
    mutating func remove(_ name: String) {
        names.removeAll { $0 == name }
        membership = membership.filter { $0.value != name }
    }
    static func fileRenamed(_ from: URL, _ to: URL) {
        var state = Self(encoded: UserDefaults.standard.string(forKey: key) ?? "{}")
        if let folder = state.membership.removeValue(forKey: from.lastPathComponent) {
            state.membership[to.lastPathComponent] = folder
            UserDefaults.standard.set(state.encoded, forKey: key)
        }
    }
    static func fileDeleted(_ url: URL) {
        var state = Self(encoded: UserDefaults.standard.string(forKey: key) ?? "{}")
        if state.membership.removeValue(forKey: url.lastPathComponent) != nil {
            UserDefaults.standard.set(state.encoded, forKey: key)
        }
    }
}

struct HomeView: View {
    @State private var justSaved: URL?
    @State private var details: [URL: String] = [:]
    @State private var files: [URL] = []
    @State private var libraryTab = 0
    @AppStorage(LibraryFolders.key) private var folderData = "{}"
    @State private var folderFilter: String?
    @State private var unfiledOnly = false
    @State private var newFolder = ""
    @State private var creatingFolder = false
    @State private var removingFolder = false
    @AppStorage("libraryFavorites") private var favoriteData = "[]"
    @AppStorage("appLanguage") private var appLanguage = "ru"
    @State private var scanning = false
    @State private var opened: URL?
    @State private var renaming: URL?
    @State private var name = ""
    @State private var query = ""
    @State private var imported: [PhotosPickerItem] = []
    @State private var working = false
    @State private var importFailed = false
    @State private var showMergePicker = false
    @State private var mergeQueue: MergeQueue?
    @State private var merging = false
    @State private var mergeFailed = false
    @State private var deleting: URL?
    @State private var selecting = false
    @State private var selected: Set<URL> = []
    @State private var deletingSelected = false
    @State private var fileError: String?
    @State private var rowFrames: [URL: CGRect] = [:]
    @State private var sweepAnchor: Int?
    @State private var sweepBase: Set<URL> = []
    @State private var sweepAdds = true

    @State private var texts: [URL: String] = [:]
    @State private var indexing = false
    @AppStorage("lock") private var lock = false
    @State private var showSettings = false
    @State private var showBackup = false
    private func didRestore(_ receipt: LibraryBackup.Receipt) {
        var updated = folders
        var starred = favorites
        for name in receipt.folders where !updated.names.contains(name) { updated.names.append(name) }
        for item in receipt.entries {
            if let folder = item.folder { updated.membership[item.name] = folder }
            if item.favorite { starred.insert(item.name) }
        }
        folderData = updated.encoded
        storeFavorites(starred)
        query = ""
        libraryTab = 0
        selectFolder(nil)
        reload()
    }

    private var deleteAlertBinding: Binding<Bool> {
        Binding(
            get: { deleting != nil },
            set: { isPresented in
                if !isPresented { deleting = nil }
            }
        )
    }

    private var fileErrorAlertBinding: Binding<Bool> {
        Binding(
            get: { fileError != nil },
            set: { isPresented in
                if !isPresented { fileError = nil }
            }
        )
    }

    private var renameAlertBinding: Binding<Bool> {
        Binding(
            get: { renaming != nil },
            set: { isPresented in
                if !isPresented { renaming = nil }
            }
        )
    }

    private var favorites: Set<String> {
        Set((try? JSONDecoder().decode([String].self, from: Data(favoriteData.utf8))) ?? [])
    }

    private func storeFavorites(_ values: Set<String>) {
        if let data = try? JSONEncoder().encode(values.sorted()) {
            favoriteData = String(decoding: data, as: UTF8.self)
        }
    }

    private func toggleFavorite(_ url: URL) {
        var values = favorites
        if values.contains(url.lastPathComponent) { values.remove(url.lastPathComponent) }
        else { values.insert(url.lastPathComponent) }
        storeFavorites(values)
    }

    private var folders: LibraryFolders { LibraryFolders(encoded: folderData) }
    private var folderTitle: String {
        if unfiledOnly { return AppLanguage.text("folder.none") }
        return folderFilter ?? AppLanguage.text("folder.all")
    }

    private func selectFolder(_ folder: String?, unfiled: Bool = false) {
        folderFilter = folder
        unfiledOnly = unfiled
        selected = []
        sweepAnchor = nil
        sweepBase = []
    }

    private func createFolder() {
        let clean = String(newFolder.trimmingCharacters(in: .whitespacesAndNewlines).prefix(80))
        guard !clean.isEmpty else { return }
        var state = folders
        if let existing = state.names.first(where: { $0.caseInsensitiveCompare(clean) == .orderedSame }) {
            selectFolder(existing)
            return
        }
        state.names.append(clean)
        state.names.sort { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
        folderData = state.encoded
        selectFolder(clean)
    }

    private func moveToFolder(_ url: URL, _ folder: String?) {
        var state = folders
        if let folder, state.names.contains(folder) { state.membership[url.lastPathComponent] = folder }
        else { state.membership.removeValue(forKey: url.lastPathComponent) }
        folderData = state.encoded
    }

    private func removeSelectedFolder() {
        guard let folderFilter else { return }
        var state = folders
        state.remove(folderFilter)
        folderData = state.encoded
        selectFolder(nil)
    }

    var shown: [URL] {
        let membership = folders.membership
        let matching = files.filter {
            let folder = membership[$0.lastPathComponent]
            if unfiledOnly && folder != nil { return false }
            if let folderFilter, folder != folderFilter { return false }
            return query.isEmpty || $0.lastPathComponent.localizedCaseInsensitiveContains(query)
                || (texts[$0]?.localizedCaseInsensitiveContains(query) ?? false)
        }
        switch libraryTab {
        case 1: return Array(matching.prefix(15))
        case 2: return matching.filter { favorites.contains($0.lastPathComponent) }
        default: return matching
        }
    }

    private var libraryHeader: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: "viewfinder.rectangular")
                    .font(.title2.bold()).foregroundStyle(.white).frame(width: 40, height: 40)
                    .background(StudioStyle.brand, in: RoundedRectangle(cornerRadius: 12))
                Text("NPS").font(.system(size: 30, weight: .bold, design: .rounded))
                Text("\(files.count)").font(.subheadline.monospacedDigit().bold()).foregroundStyle(.secondary)
                    .padding(.horizontal, 10).padding(.vertical, 4)
                    .background(.quaternary, in: Capsule())
                Spacer()
                Button { showBackup = true } label: {
                    Image(systemName: "icloud.and.arrow.up").font(.title2).frame(width: 44, height: 44)
                }
                .disabled(working || merging || selecting)
                .accessibilityLabel(studio("Копия библиотеки","Library backup"))
                .accessibilityIdentifier("cloud")
            }
            Picker("", selection: $libraryTab) {
                Text(AppLanguage.text("library.all")).tag(0)
                Text(AppLanguage.text("library.recent")).tag(1)
                Text(AppLanguage.text("library.favorites")).tag(2)
            }
            .pickerStyle(.segmented)
            .onChange(of: libraryTab) { _, _ in selected = [] }
            folderBar
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
        .background(.bar)
    }

    private var folderBar: some View {
        HStack {
            Menu {
                Button(AppLanguage.text("folder.all")) { selectFolder(nil) }
                Button(AppLanguage.text("folder.none")) { selectFolder(nil, unfiled: true) }
                ForEach(folders.names, id: \.self) { name in
                    Button(name) { selectFolder(name) }
                }
                if folderFilter != nil {
                    Button(role: .destructive) { removingFolder = true } label: {
                        Label(AppLanguage.text("folder.remove"), systemImage: "folder.badge.minus")
                    }
                }
            } label: {
                Label(folderTitle, systemImage: "folder")
                    .lineLimit(1)
            }
            Spacer()
            Button {
                newFolder = ""
                creatingFolder = true
            } label: {
                Image(systemName: "folder.badge.plus")
            }
            .accessibilityLabel(AppLanguage.text("folder.new"))
        }
        .font(.subheadline)
        .disabled(selecting || working || merging)
    }

    /// Читает текст документов, пока открыт поиск. Результат кэшируется на диске.
    @MainActor
    func buildIndex() async {
        guard query.count >= 2 else {
            indexing = false
            return
        }
        indexing = true
        for url in files {
            if Task.isCancelled { return }
            let text = await runInBackground { indexedText(url) }
            if Task.isCancelled { return }
            texts[url] = text
        }
        indexing = false
    }

    var body: some View {
        NavigationStack {
            homeContent
        }
    }

    private var homeStage1: some View {
        homeList
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .safeAreaInset(edge: .top, spacing: 0) { libraryHeader }
            .toolbar { homeToolbar }
            .sheet(isPresented: $showBackup, onDismiss: reload) {
                BackupPanel(files: files, folders: folders, favorites: favorites, installed: didRestore)
            }
            .sheet(isPresented: $showSettings) { AppSettingsSheet(selection: $appLanguage) }
    }

    private var homeStage2: some View {
        homeStage1
            .overlay { homeOverlay }
            .sheet(item: $mergeQueue) { queue in
                MergeOrder(urls: queue.urls, merge: mergePDFs)
            }
            .fileImporter(isPresented: $showMergePicker,
                          allowedContentTypes: [.pdf],
                          allowsMultipleSelection: true,
                          onCompletion: handleMergeImport)
    }

    private var homeStage3: some View {
        homeStage2
            .onChange(of: imported) { _, value in importedChanged(value) }
            .alert(AppLanguage.text("photo.error.title"), isPresented: $importFailed) {}
            .alert(AppLanguage.text("merge.error.title"), isPresented: $mergeFailed) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(AppLanguage.text("merge.error.message"))
            }
    }

    private var homeStage4: some View {
        homeStage3
            .alert(AppLanguage.text("delete.file.center"),
                   isPresented: deleteAlertBinding,
                   presenting: deleting) { url in
                Button(AppLanguage.text("cancel"), role: .cancel) { deleting = nil }
                Button(AppLanguage.text("yes"), role: .destructive) {
                    do {
                        try FileManager.default.removeItem(at: url)
                        LibraryFolders.fileDeleted(url)
                    }
                    catch { fileError = AppLanguage.text("delete.error") }
                    reload()
                }
            } message: { url in
                Text(url.lastPathComponent)
            }
            .alert(AppLanguage.text("app.name"), isPresented: fileErrorAlertBinding) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(fileError ?? "")
            }
            .searchable(text: $query, prompt: AppLanguage.text("search"))
    }

    private var homeStage5: some View {
        homeStage4
            .task(id: query.count >= 2) { await buildIndex() }
            .safeAreaInset(edge: .bottom) { bottomBar }
            .alert(AppLanguage.text("delete.selected").replacingOccurrences(of: "%@", with: "\(selected.count)"),
                   isPresented: $deletingSelected) {
                Button(AppLanguage.text("cancel"), role: .cancel) {}
                Button(AppLanguage.text("yes"), role: .destructive) { deleteSelected() }
            }
    }

    private var homeStage6: some View {
        homeStage5
            .navigationDestination(item: $opened) { url in DocumentView(url: url).preferredColorScheme(.dark) }
            .fullScreenCover(isPresented: $scanning, onDismiss: {
                if let url = justSaved {
                    reload()
                    opened = url
                    justSaved = nil
                }
            }) {
                ScanFlow(saved: { justSaved = $0 }).preferredColorScheme(.dark)
            }
            .alert(AppLanguage.text("rename"), isPresented: renameAlertBinding) {
                TextField(AppLanguage.text("name.placeholder"), text: $name)
                Button(AppLanguage.text("save")) { rename() }
                Button(AppLanguage.text("cancel"), role: .cancel) {}
            }
    }

    private var homeContent: some View {
        homeStage6
            .onAppear(perform: reload)
            .onChange(of: opened) { _, value in openedChanged(value) }
            .alert(AppLanguage.text("folder.new"), isPresented: $creatingFolder) {
                TextField(AppLanguage.text("name.placeholder"), text: $newFolder)
                Button(AppLanguage.text("save"), action: createFolder)
                Button(AppLanguage.text("cancel"), role: .cancel) {}
            }
            .alert(AppLanguage.text("folder.remove"), isPresented: $removingFolder) {
                Button(AppLanguage.text("delete"), role: .destructive, action: removeSelectedFolder)
                Button(AppLanguage.text("cancel"), role: .cancel) {}
            } message: { Text(AppLanguage.text("folder.remove.note")) }
    }

    private func openedChanged(_ value: URL?) {
        guard value == nil else { return }
        reload()
    }

    private func importedChanged(_ items: [PhotosPickerItem]) {
        guard !items.isEmpty else { return }
        importPhotos(items)
    }

    private func handleMergeImport(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            guard urls.count >= 2 else {
                mergeFailed = true
                return
            }
            mergeQueue = MergeQueue(urls: urls)
        case .failure:
            mergeFailed = true
        }
    }

    @ViewBuilder
    private var homeList: some View {
        List {
            if indexing { ProgressView(AppLanguage.text("read.docs")) }
            if shown.isEmpty && !files.isEmpty && query.isEmpty {
                Text(AppLanguage.text("library.empty")).foregroundStyle(.secondary)
            }
            ForEach(shown, id: \.self) { url in
                row(url)
                    .padding(12)
                    .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18))
                    .listRowInsets(EdgeInsets(top: 5, leading: 14, bottom: 5, trailing: 14))
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                    .background {
                        GeometryReader { geometry in
                            Color.clear.preference(key: FileRowFramesKey.self,
                                                   value: [url: geometry.frame(in: .global)])
                        }
                    }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(Color(uiColor: .systemGroupedBackground))
        .overlay {
            if files.isEmpty && query.isEmpty {
                EmptyLibraryBrand()
            } else if !query.isEmpty && shown.isEmpty && !indexing {
                ContentUnavailableView.search(text: query)
            }
        }
        .onPreferenceChange(FileRowFramesKey.self) { rowFrames = $0 }
        .overlay {
            FileSweepGesture(enabled: selecting && !working && !merging,
                             canBegin: { point in rowFrames.values.contains { $0.contains(point) } },
                             canBeginVertical: { point in
                                 rowFrames.values.contains { rect in
                                     rect.contains(point) && (AppLanguage.current == "ar"
                                         ? point.x > rect.maxX - 48 : point.x < rect.minX + 48)
                                 }
                             },
                             changed: updateSweep,
                             ended: { sweepAnchor = nil; sweepBase = [] })
                .allowsHitTesting(false)
        }
        .onChange(of: selecting) { _, _ in sweepAnchor = nil; sweepBase = [] }
        .onChange(of: query) { _, _ in sweepAnchor = nil; sweepBase = [] }
    }

    @ToolbarContentBuilder
    private var homeToolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Button(selecting ? AppLanguage.text("done") : AppLanguage.text("choose")) {
                selecting.toggle()
                selected = []
            }
            .disabled(working || merging)
        }
        ToolbarItemGroup(placement: .topBarTrailing) {
            Button { toggleLock() } label: {
                Label(lock ? AppLanguage.text("lock.off") : AppLanguage.text("lock.on"), systemImage: lock ? "lock.fill" : "lock.open")
            }
            Button { showSettings = true } label: {
                Label(AppLanguage.text("settings"), systemImage: "gearshape")
            }
            Button {
                showMergePicker = true
            } label: {
                Label(AppLanguage.text("merge"), systemImage: "doc.on.doc")
            }
            .disabled(working || merging)
        }
    }

    @ViewBuilder
    private var homeOverlay: some View {
        if merging {
            ProgressView(AppLanguage.text("merge.progress"))
        } else if working {
            ProgressView(AppLanguage.text("working"))
        }
    }

    func importPhotos(_ items: [PhotosPickerItem]) {
        guard !items.isEmpty else { return }
        working = true
        Task { @MainActor in
            let batchDir = FileManager.default.temporaryDirectory.appendingPathComponent("import-\(UUID().uuidString)", isDirectory: true)
            var imageURLs: [URL] = []
            var failedCount = 0
            do {
                try FileManager.default.createDirectory(at: batchDir, withIntermediateDirectories: true)
                for (index, item) in items.enumerated() {
                    if let data = try? await item.loadTransferable(type: Data.self),
                       let image = UIImage(data: data) {
                        let target = batchDir.appendingPathComponent(String(format: "%06d.jpg", index))
                        let ok = await runInBackground { () -> Bool in
                            guard let jpeg = Page(image).render().jpegData(compressionQuality: 0.95) else { return false }
                            return (try? jpeg.write(to: target, options: .atomic)) != nil
                        }
                        if ok { imageURLs.append(target) } else { failedCount += 1 }
                    } else { failedCount += 1 }
                    ciContext.clearCaches()
                }

                let destination = freeURL("\(AppLanguage.text("f.scan")) \(stamp())")
                let sources = imageURLs
                let searchable = PDFFileBuilder.searchableOnSave
                let written = try await runInBackground { Result { try PDFFileBuilder.write(imageURLs: sources, to: destination, searchable: searchable) } }
                    .get()
                importFailed = written == 0 || failedCount > 0 || written != items.count
                try? FileManager.default.removeItem(at: batchDir)
                imported = []
                working = false
                reload()
                if written > 0 { opened = destination }
            } catch {
                try? FileManager.default.removeItem(at: batchDir)
                importFailed = true
                imported = []
                working = false
            }
        }
    }

    func mergePDFs(_ urls: [URL]) {
        guard urls.count >= 2, !merging else { return }
        merging = true

        let destination = freeURL("\(AppLanguage.text("f.merged")) \(stamp())")

        DispatchQueue.global(qos: .userInitiated).async {
            let success = PDFDocumentStore.merge(urls, to: destination)
            DispatchQueue.main.async {
                merging = false
                if success {
                    reload()
                    opened = destination
                } else {
                    mergeFailed = true
                }
            }
        }
    }

    func toggleLock() {
        // без этой строки в Info.plist обращение к Face ID роняет приложение
        guard Bundle.main.object(forInfoDictionaryKey: "NSFaceIDUsageDescription") != nil else {
            fileError = AppLanguage.text("faceid.key")
            return
        }
        Task { @MainActor in
            if await authenticate() { lock.toggle() }
        }
    }

    @ViewBuilder
    var bottomBar: some View {
        if selecting {
            HStack {
                ShareLink(items: files.filter { selected.contains($0) }) {
                    Label(AppLanguage.text("share"), systemImage: "square.and.arrow.up")
                }
                .disabled(selected.isEmpty)
                Spacer()
                Button(selected.isSuperset(of: shown) ? AppLanguage.text("select.none") : AppLanguage.text("select.all")) {
                    selected = selected.isSuperset(of: shown) ? [] : Set(shown)
                }
                Spacer()
                Button(role: .destructive) { deletingSelected = true } label: {
                    Label(AppLanguage.format("delete.n", selected.count), systemImage: "trash")
                }
                .disabled(selected.isEmpty)
            }
            .padding()
            .background(.bar)
        } else {
            HStack(spacing: 16) {
                PhotosPicker(selection: $imported, selectionBehavior: .ordered, matching: .images) {
                    Image(systemName: "photo.on.rectangle").font(.title2)
                        .frame(width: 54, height: 54).background(.regularMaterial, in: Circle())
                }
                .accessibilityLabel(AppLanguage.text("from.photos"))
                Button { scanning = true } label: {
                    Label(AppLanguage.text("start.scan"), systemImage: "camera.fill")
                        .font(.headline).foregroundStyle(.white)
                        .padding(.horizontal, 22).frame(height: 54)
                        .background(StudioStyle.brand, in: Capsule())
                }.accessibilityIdentifier("open-camera")
            }
            .disabled(working || merging)
            .shadow(color: .black.opacity(0.17), radius: 7, y: 3)
            .padding()
        }
    }

    func deleteSelected() {
        var failures = 0
        for url in selected {
            do {
                try FileManager.default.removeItem(at: url)
                LibraryFolders.fileDeleted(url)
            }
            catch { failures += 1 }
        }
        selected = []
        selecting = false
        reload()
        if failures > 0 { fileError = AppLanguage.format("delete.fail.n", failures) }
    }

    /// Baseline + contiguous range: crossing a row twice never toggles it twice.
    private func updateSweep(_ point: CGPoint, _ beginning: Bool) {
        guard selecting, !shown.isEmpty else { return }
        let visible = shown.enumerated().compactMap { index, url -> (Int, CGRect)? in
            guard let rect = rowFrames[url], rect.height > 0 else { return nil }
            return (index, rect)
        }
        guard let hit = visible.min(by: { abs($0.1.midY - point.y) < abs($1.1.midY - point.y) }) else { return }
        let index = hit.0
        if beginning || sweepAnchor == nil {
            sweepAnchor = index
            sweepBase = selected
            sweepAdds = !selected.contains(shown[index])
        }
        guard let start = sweepAnchor, shown.indices.contains(start) else { return }
        let range = Set(shown[min(start, index)...max(start, index)])
        selected = sweepAdds ? sweepBase.union(range) : sweepBase.subtracting(range)
    }

    func toggle(_ url: URL) {
        if selected.contains(url) {
            selected.remove(url)
        } else {
            selected.insert(url)
        }
    }

    func compress(_ url: URL) {
        guard !working else { return }
        working = true
        let destination = freeURL(url.deletingPathExtension().lastPathComponent + " (\(AppLanguage.text("f.compressed")))")
        Task { @MainActor in
            let result = await runInBackground { compressPDF(url, to: destination) }
            working = false
            reload()
            fileError = result
        }
    }

    func row(_ url: URL) -> some View {
        HStack(spacing: 12) {
            if selecting {
                Image(systemName: selected.contains(url) ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundStyle(.tint)
                    .onTapGesture { toggle(url) }
            }
            Button {
                if selecting { toggle(url) } else { opened = url }
            } label: {
                HStack(spacing: 12) {
                    Thumbnail(url: url)
                    VStack(alignment: .leading, spacing: 6) {
                        Text(url.deletingPathExtension().lastPathComponent)
                            .font(.headline).lineLimit(2)
                        if let folder = folders.membership[url.lastPathComponent] {
                            Label(folder, systemImage: "folder").font(.caption2).lineLimit(1)
                        }
                        if favorites.contains(url.lastPathComponent) {
                            Image(systemName: "star.fill").font(.caption).foregroundStyle(.yellow)
                        }
                        Text(details[url] ?? "PDF").font(.caption).foregroundStyle(.secondary)
                    }.multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                }.contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityIdentifier("document-" + url.lastPathComponent)
            if !selecting {
                ShareLink(item: url) {
                    Image(systemName: "square.and.arrow.up").frame(width: 40, height: 44)
                }.buttonStyle(.borderless).accessibilityLabel(AppLanguage.text("share"))
            }
            Menu {
                Button { opened = url } label: { Label(AppLanguage.text("open"), systemImage: "doc.text") }
                Menu {
                    Button(AppLanguage.text("folder.none")) { moveToFolder(url, nil) }
                    ForEach(folders.names, id: \.self) { folder in
                        Button(folder) { moveToFolder(url, folder) }
                    }
                } label: { Label(AppLanguage.text("folder.move"), systemImage: "folder") }
                Button { toggleFavorite(url) } label: {
                    Label(AppLanguage.text("library.favorites"), systemImage: favorites.contains(url.lastPathComponent) ? "star.slash" : "star")
                }
                Button {
                    compress(url)
                } label: { Label(AppLanguage.text("compress.action"), systemImage: "arrow.down.doc") }
                ShareLink(item: url) { Label(AppLanguage.text("share.action"), systemImage: "square.and.arrow.up") }
                Button {
                    name = url.deletingPathExtension().lastPathComponent
                    renaming = url
                } label: { Label(AppLanguage.text("rename"), systemImage: "pencil") }
                Button(role: .destructive) { deleting = url } label: { Label(AppLanguage.text("delete"), systemImage: "trash") }
            } label: {
                Image(systemName: "ellipsis").frame(width: 44, height: 44)
            }
            .opacity(selecting ? 0 : 1)
            .disabled(selecting)
        }
    }

    func rename() {
        let clean = name.replacingOccurrences(of: "/", with: "-").trimmingCharacters(in: .whitespacesAndNewlines)
        defer { reload() }
        guard let url = renaming, !clean.isEmpty, clean != url.deletingPathExtension().lastPathComponent else { return }
        guard !clean.hasPrefix(".") else {
            fileError = AppLanguage.text("name.dot")
            return
        }
        do {
            let destination = docs.appendingPathComponent(clean + ".pdf")
            try FileManager.default.moveItem(at: url, to: destination)
            LibraryFolders.fileRenamed(url, destination)
            var values = favorites
            if values.remove(url.lastPathComponent) != nil {
                values.insert(destination.lastPathComponent)
                storeFavorites(values)
            }
        } catch {
            fileError = AppLanguage.text("rename.fail")
        }
    }

    func reload() {
        let all = (try? FileManager.default.contentsOfDirectory(at: docs, includingPropertiesForKeys: [.contentModificationDateKey, .fileSizeKey],
                                                               options: .skipsHiddenFiles)) ?? []
        details = [:]
        files = all.filter { $0.pathExtension.lowercased() == "pdf" }
            .sorted { fileDate($0, .contentModificationDateKey) > fileDate($1, .contentModificationDateKey) }
        for url in files {
            let date = fileDate(url, .contentModificationDateKey).formatted(date: .abbreviated, time: .omitted)
            let bytes = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
            let size = ByteCountFormatter.string(fromByteCount: Int64(bytes), countStyle: .file)
            details[url] = "PDF · " + date + " · " + size
        }
    }
}

let thumbnails: NSCache<NSString, UIImage> = {
    let cache = NSCache<NSString, UIImage>()
    cache.countLimit = 80
    cache.totalCostLimit = 16 * 1024 * 1024
    return cache
}()

struct Thumbnail: View {
    let url: URL
    @State private var image: UIImage?

    var key: String { "\(url.path)|\(fileDate(url, .contentModificationDateKey).timeIntervalSince1970)" }

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image).resizable().aspectRatio(contentMode: .fit)
            } else {
                Image(systemName: "doc").foregroundStyle(.secondary)
            }
        }
        .frame(width: 60, height: 80)
        .task(id: key) {
            let cacheKey = key as NSString
            if let cached = thumbnails.object(forKey: cacheKey) {
                image = cached
                return
            }
            let source = url
            guard let made = await runDisposableImageWork({
                PDFDocument(url: source)?.page(at: 0)?.thumbnail(of: CGSize(width: 180, height: 240), for: .mediaBox)
            }), !Task.isCancelled else { return }
            if let made {
                let cost = (made.cgImage?.bytesPerRow ?? 0) * (made.cgImage?.height ?? 0)
                thumbnails.setObject(made, forKey: cacheKey, cost: cost)
            }
            image = made
        }
    }
}

/// Сохраняет изменения через временный файл: исходный PDF не перезаписывается,
/// пока новая версия полностью не записана.
enum PDFDocumentStore {
    static func writeAtomically(_ document: PDFDocument, to destination: URL) -> Bool {
        let temporary = destination.deletingLastPathComponent()
            .appendingPathComponent(".scanpro-edit-\(UUID().uuidString).pdf")
        guard document.write(to: temporary) else {
            try? FileManager.default.removeItem(at: temporary)
            return false
        }

        do {
            if FileManager.default.fileExists(atPath: destination.path) {
                _ = try FileManager.default.replaceItemAt(destination, withItemAt: temporary)
            } else {
                try FileManager.default.moveItem(at: temporary, to: destination)
            }
            return true
        } catch {
            try? FileManager.default.removeItem(at: temporary)
            return false
        }
    }

    static func exportPage(_ page: PDFPage, to destination: URL) -> Bool {
        let singlePage = PDFDocument()
        guard let data = page.dataRepresentation,
              let source = PDFDocument(data: data),
              let copy = source.page(at: 0) else { return false }
        singlePage.insert(copy, at: 0)
        return writeAtomically(singlePage, to: destination)
    }

    /// Объединяет PDF в указанном порядке, сохраняя векторный текст и качество страниц.
    static func merge(_ urls: [URL], to destination: URL) -> Bool {
        guard urls.count >= 2 else { return false }
        let merged = PDFDocument()
        var expectedPages = 0
        var holders: [PDFDocument] = [] // источники страниц живут до записи файла

        for url in urls {
            let accessed = url.startAccessingSecurityScopedResource()
            defer {
                if accessed { url.stopAccessingSecurityScopedResource() }
            }

            guard let source = PDFDocument(url: url), source.pageCount > 0 else {
                return false
            }
            expectedPages += source.pageCount

            for index in 0..<source.pageCount {
                autoreleasepool {
                    guard let sourcePage = source.page(at: index),
                          let data = sourcePage.dataRepresentation,
                          let onePageDocument = PDFDocument(data: data),
                          let copiedPage = onePageDocument.page(at: 0) else {
                        return
                    }
                    holders.append(onePageDocument)
                    merged.insert(copiedPage, at: merged.pageCount)
                }
            }
        }

        guard expectedPages > 0, merged.pageCount == expectedPages else { return false }
        return withExtendedLifetime(holders) { writeAtomically(merged, to: destination) }
    }
}

final class FitPDFView: PDFView {
    private var fitted = CGSize.zero

    override func layoutSubviews() {
        super.layoutSubviews()
        if document != nil && bounds.size != fitted && bounds.width > 0 {
            fitted = bounds.size
            fit()
        }
    }

    func fit() {
        let best = scaleFactorForSizeToFit
        if best <= 0 { return }
        minScaleFactor = best * 0.5
        maxScaleFactor = best * 8
        scaleFactor = best
    }
}

final class PDFHolder {
    let view = FitPDFView()
}

struct PDFScreen: UIViewRepresentable {
    let holder: PDFHolder
    func makeUIView(context: Context) -> PDFView {
        // iOS PDFKit selects an existing text layer without a separate enable flag.
        return holder.view
    }
    func updateUIView(_ v: PDFView, context: Context) {}
}

struct DocumentView: View {
    let url: URL
    @State private var activeURL: URL
    @AppStorage("book") private var bookMode = false
    @State private var holder = PDFHolder()
    @State private var picked: [PhotosPickerItem] = []
    @State private var failed = false
    @State private var notice: String?
    @State private var holders: [PDFDocument] = []
    @State private var working = false
    @State private var signing = false
    @State private var editing: EditTarget?
    @State private var thumbnailsVisible = true
    @State private var lastOrder: [PDFPage] = []
    @State private var lastIndex = 0
    @State private var selectedPages: Set<ObjectIdentifier> = []
    @State private var currentPageTick = 0
    @State private var showOrder = false
    @State private var showMergePicker = false
    @State private var scanning = false
    @State private var pageList: [PDFPage] = []
    @State private var recognized: RecognizedText?
    @State private var protectionTarget: PDFProtectionTarget?
    @State private var qrResult: QRPageResult?
    @State private var renamePrompt = false
    @State private var showSearch = false
    @State private var documentName: String
    @State private var pendingDelete: PDFPage?
    @State private var deleteConfirmation = false
    @State private var deleteSelectedConfirmation = false
    @Environment(\.dismiss) private var dismiss

    init(url: URL) {
        self.url = url
        _activeURL = State(initialValue: url)
        _documentName = State(initialValue: url.deletingPathExtension().lastPathComponent)
    }

    private var noticeAlertBinding: Binding<Bool> {
        Binding(get: { notice != nil }, set: { if !$0 { notice = nil } })
    }
    private var renameBinding: Binding<Bool> {
        Binding(get: { renamePrompt }, set: { renamePrompt = $0 })
    }
    private var deleteBinding: Binding<Bool> {
        Binding(get: { deleteConfirmation }, set: { deleteConfirmation = $0 })
    }

    private var currentPageIndex: Int {
        _ = currentPageTick
        guard let document = holder.view.document, let page = holder.view.currentPage else { return 0 }
        let index = document.index(for: page)
        return index == NSNotFound ? 0 : index
    }

    private var renameLabel: String { AppLanguage.text("rename.document") + ": " + documentName }
    private var pageCounter: String {
        let number: String = String(currentPageIndex + 1)
        let total: String = String(pageList.count)
        return AppLanguage.format("page.of", number, total)
    }
    private func moveCurrent(_ step: Int) {
        let start = currentPageIndex, end = start + step
        guard pageList.indices.contains(start), pageList.indices.contains(end) else { return }
        var result = pageList
        result.swapAt(start, end)
        reorder(result)
    }

    private func undoPages() {
        guard !lastOrder.isEmpty, let doc = holder.view.document else { return }
        let restored = lastOrder
        while doc.pageCount > 0 { doc.removePage(at: doc.pageCount-1) }
        for page in restored { doc.insert(page, at: doc.pageCount) }
        save()
        if let page = doc.page(at: min(lastIndex, doc.pageCount-1)) { holder.view.go(to: page) }
    }

    private var selectedMessage: String { AppLanguage.format("selected.pages.message", selectedPages.count) }
    private func pageTitle(_ page: PDFPage) -> String {
        let index: Int = holder.view.document?.index(for: page) ?? 0
        return AppLanguage.format("page.number", index + 1)
    }

    var content: some View {
        VStack(spacing: 0) {
            PDFScreen(holder: holder)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(uiColor: .secondarySystemBackground))

            if !pageList.isEmpty {
                VStack(spacing: 2) {
                    HStack(spacing: 8) {
                    Button(action: undoPages) { Image(systemName: "arrow.uturn.backward").frame(width: 42, height: 42) }
                        .disabled(lastOrder.isEmpty).accessibilityLabel(AppLanguage.text("clean.undo"))
                        .accessibilityIdentifier("undo-pages")
                    Spacer(minLength: 0)
                    Button { moveCurrent(-1) } label: { Image(systemName: "arrow.left").frame(width: 38, height: 42) }
                        .disabled(currentPageIndex == 0).accessibilityLabel(AppLanguage.text("pages.move.before"))
                        .accessibilityIdentifier("page-back")
                    Button {
                        withAnimation(.snappy(duration: 0.22)) { thumbnailsVisible.toggle() }
                    } label: {
                        HStack(spacing: 6) {
                            Text(pageCounter)
                                .font(.subheadline.weight(.semibold).monospacedDigit())
                            Image(systemName: thumbnailsVisible ? "chevron.down" : "chevron.up")
                                .font(.caption.weight(.bold))
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(.thinMaterial, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(thumbnailsVisible ? AppLanguage.text("page.hidden") : AppLanguage.text("page.shown"))

                    .accessibilityIdentifier("toggle-pages")
                    Button { moveCurrent(1) } label: { Image(systemName: "arrow.right").frame(width: 38, height: 42) }
                        .disabled(currentPageIndex + 1 >= pageList.count).accessibilityLabel(AppLanguage.text("pages.move.after"))
                        .accessibilityIdentifier("page-next")
                    Spacer(minLength: 0)
                    Button {
                        if let current = holder.view.currentPage { requestDelete(current) }
                    } label: { Image(systemName: "trash").frame(width: 42, height: 42) }
                    .tint(.red).disabled(pageList.count <= 1).accessibilityLabel(AppLanguage.text("delete.page"))
                    .accessibilityIdentifier("delete-current")
                    }
                    .padding(.horizontal, 12)
                    if thumbnailsVisible {
                        PageFilmstrip(pages: pageList,
                                      currentIndex: currentPageIndex,
                                      enabled: !working,
                                      open: { index in
                                          if let page = holder.view.document?.page(at: index) { holder.view.go(to: page) }
                                      },
                                      reorder: { reorder($0) },
                                      delete: { requestDelete($0) })
                            .frame(height: 186)
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                    }
                }
                .padding(.top, 8)
                .padding(.bottom, 4)
                .background(.ultraThinMaterial)
            }
        }
    }

    private var documentStage1: some View {
        content
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarBackButtonHidden(true)
    }

    private var documentStage2: some View {
        documentStage1
            .toolbar { documentToolbar }
            .disabled(working)
            .overlay { if working { ProgressView(AppLanguage.text("working")) } }
    }

    private var documentStage3: some View {
        documentStage2
            .safeAreaInset(edge: .bottom, spacing: 0) { editorToolbar }
            .fullScreenCover(isPresented: $scanning) {
                ScanFlow(saved: { appendScannedPages(from: $0) })
            }
            .fullScreenCover(item: $editing) { target in
                CropExisting(page: target.edit, number: target.number,
                             apply: { replace(target.source, with: $0) })
            }
    }

    private var documentStage4: some View {
        documentStage3
            .sheet(isPresented: $signing) { SignaturePad(apply: sign) }
            .sheet(item: $protectionTarget) { target in
                PDFProtectionSheet(target: target)
            }
            .sheet(item: $qrResult) { item in QRPageSheet(result: item) }
            .sheet(item: $recognized) { item in
                TextSheet(text: item.value, filename: currentFileName, warning: item.warning, pdf: item.pdf)
            }
            .sheet(isPresented: $showSearch) {
                PDFSearchSheet(document: holder.view.document, select: { selection in
                    holder.view.setCurrentSelection(selection, animate: true)
                    if let page = selection.pages.first { holder.view.go(to: page) }
                })
            }
    }

    private var documentStage5: some View {
        documentStage4
            .sheet(isPresented: $showOrder) { orderSheet }
            .fileImporter(isPresented: $showMergePicker, allowedContentTypes: [.pdf], allowsMultipleSelection: true) { result in
                switch result {
                case .success(let urls): mergePDFs(urls)
                case .failure: notice = AppLanguage.text("merge.pick.failed")
                }
            }
            .alert(AppLanguage.text("rename.document"), isPresented: renameBinding) {
                TextField(AppLanguage.text("name.placeholder"), text: $documentName)
                Button(AppLanguage.text("save"), action: renameDocument)
                Button(AppLanguage.text("cancel"), role: .cancel) { documentName = currentFileName }
            }
    }

    private var documentStage6: some View {
        documentStage5
            .alert(AppLanguage.text("delete.pages"), isPresented: $deleteSelectedConfirmation) {
                Button(AppLanguage.text("cancel"), role: .cancel) {}
                Button(AppLanguage.text("yes"), role: .destructive) { removeSelectedPages() }
            } message: {
                Text(selectedMessage)
            }
            .alert(AppLanguage.text("delete.page.center"), isPresented: deleteBinding,
                   presenting: pendingDelete) { page in
                Button(AppLanguage.text("cancel"), role: .cancel) { pendingDelete = nil }
                Button(AppLanguage.text("yes"), role: .destructive) { remove(page) }
            } message: { page in
                Text(pageTitle(page))
            }
            .onAppear {
                guard holder.view.document == nil else { return }
                holder.view.document = PDFDocument(url: url)
                holder.view.setNeedsLayout()
                refreshPages()
            }
    }

    private var documentStage7: some View {
        documentStage6
            .onReceive(NotificationCenter.default.publisher(for: .PDFViewPageChanged, object: holder.view)) { _ in
                currentPageTick &+= 1
            }
            .onChange(of: picked) { _, value in addPickedImages(value) }
            .alert(AppLanguage.text("save.changes.failed"), isPresented: $failed) {}
    }

    var body: some View {
        documentStage7
            .alert(AppLanguage.text("app.error"), isPresented: noticeAlertBinding) {
                Button(AppLanguage.text("alert.ok"), role: .cancel) { notice = nil }
            } message: { Text(notice ?? "") }
    }

    @ToolbarContentBuilder
    private var documentToolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) { homeButton }
        ToolbarItem(placement: .principal) { titleButton }
        ToolbarItemGroup(placement: .topBarTrailing) {
            Button(action: recognize) {
                Image(systemName: "text.viewfinder")
            }
            .accessibilityLabel(AppLanguage.text("recognize")).accessibilityIdentifier("ocr")
            .disabled(working || pageList.isEmpty)
            Menu {
                ShareLink(item: activeURL) {
                    Label(AppLanguage.text("export"), systemImage: "square.and.arrow.up")
                }
                Button {
                    guard let data = holder.view.document?.dataRepresentation() else {
                        notice = AppLanguage.text("pdf.protect.fail"); return
                    }
                    protectionTarget = PDFProtectionTarget(data: data, filename: currentFileName)
                } label: {
                    Label(AppLanguage.text("pdf.protect"), systemImage: "lock.doc")
                }
            } label: {
                Image(systemName: "square.and.arrow.up")
            }
            .accessibilityLabel(AppLanguage.text("export"))
            .disabled(working || pageList.isEmpty)
        }
    }

    private var homeButton: some View {
        Button { dismiss() } label: { Label(AppLanguage.text("home"), systemImage: "house") }.accessibilityIdentifier("library-home")
            .disabled(working)
    }

    private var titleButton: some View {
        Button { renamePrompt = true } label: {
            HStack(spacing: 5) {
                Text(documentName).lineLimit(1)
                Image(systemName: "pencil").font(.caption)
            }
            .font(.headline)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(renameLabel)
    }

    @ViewBuilder
    private var orderSheet: some View {
        if let document = holder.view.document {
            PageOrganizer(document: document, apply: reorder)
        }
    }

    private var editorToolbar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 18) {
                PhotosPicker(selection: $picked, selectionBehavior: .ordered, matching: .images) {
                    editorTool(AppLanguage.text("add"), "photo.badge.plus")
                }
                editorButton(AppLanguage.text("scan"), "doc.viewfinder") { scanning = true }
                editorButton(AppLanguage.text("crop.page"), "crop.rotate") {
                    if let page = holder.view.currentPage { editPage(page) }
                }
                editorButton(AppLanguage.text("rotate"), "rotate.right") {
                    if let page = holder.view.currentPage { rotate(page) }
                }
                editorButton(AppLanguage.text("rotate.left"), "rotate.left") {
                    if let page = holder.view.currentPage { rotate(page, clockwise: false) }
                }
                editorButton(AppLanguage.text("duplicate"), "plus.square.on.square") { duplicateCurrentPage() }
                editorButton(AppLanguage.text("merge"), "doc.on.doc") { showMergePicker = true }
                editorButton(AppLanguage.text("split"), "square.split.2x1") { exportCurrentPage() }
                editorButton(AppLanguage.text("find"), "magnifyingglass") { showSearch = true }
                editorButton(AppLanguage.text("signature"), "signature") { signing = true }
                editorButton(AppLanguage.text("qr.scan"), "qrcode.viewfinder") { recognizeQR() }
                editorButton(AppLanguage.text("delete"), "trash", destructive: true) {
                    if let page = holder.view.currentPage { requestDelete(page) }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
        }
        .background(.ultraThinMaterial)
    }

    private func editorTool(_ title: String, _ symbol: String, destructive: Bool = false) -> some View {
        VStack(spacing: 5) {
            Image(systemName: symbol).font(.system(size: 18, weight: .medium))
                .foregroundStyle(destructive ? Color.red : Color.cyan)
                .frame(width: 44, height: 34).background(.thinMaterial, in: RoundedRectangle(cornerRadius: 12))
            Text(title).font(.caption2)
        }
        .foregroundStyle(destructive ? Color.red : Color.primary)
        .frame(minWidth: 54, minHeight: 44)
        .contentShape(Rectangle())
    }

    private func editorButton(_ title: String, _ symbol: String, destructive: Bool = false,
                              action: @escaping () -> Void) -> some View {
        Button(action: action) { editorTool(title, symbol, destructive: destructive) }.accessibilityIdentifier("pdf-" + symbol)
            .buttonStyle(.plain)
            .disabled(working)
    }

    private var currentFileName: String { activeURL.deletingPathExtension().lastPathComponent }

    func renameDocument() {
        let clean = documentName
            .replacingOccurrences(of: "/", with: "-")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty, !clean.hasPrefix(".") else {
            notice = AppLanguage.text("name.invalid")
            documentName = currentFileName
            return
        }
        guard clean != currentFileName else { return }
        let destination = activeURL.deletingLastPathComponent().appendingPathComponent(clean).appendingPathExtension("pdf")
        guard destination.standardizedFileURL != activeURL.standardizedFileURL else { return }
        guard !FileManager.default.fileExists(atPath: destination.path) else {
            notice = AppLanguage.text("name.exists")
            documentName = currentFileName
            return
        }
        do {
            try FileManager.default.moveItem(at: activeURL, to: destination)
            LibraryFolders.fileRenamed(activeURL, destination)
            activeURL = destination
            if let updatedDocument = PDFDocument(url: destination) {
                holder.view.document = updatedDocument
                holder.view.setNeedsLayout()
                refreshPages()
            }
            documentName = clean
            notice = AppLanguage.text("renamed")
        } catch {
            notice = AppLanguage.text("rename.fail")
            documentName = currentFileName
        }
    }

    func appendScannedPages(from sourceURL: URL) {
        guard !working, let doc = holder.view.document else { return }
        working = true
        Task { @MainActor in
            defer { working = false }
            // ScanFlow has already cleared JPEG drafts. Read the saved PDF, not deleted files.
            let additions = await runInBackground { () -> [(PDFDocument, PDFPage)]? in
                guard let source = PDFDocument(url: sourceURL), source.pageCount > 0 else { return nil }
                var pages: [(PDFDocument, PDFPage)] = []
                for index in 0..<source.pageCount {
                    guard let data = source.page(at: index)?.dataRepresentation,
                          let single = PDFDocument(data: data), let page = single.page(at: 0) else { return nil }
                    pages.append((single, page))
                }
                return pages
            }
            guard let additions, !additions.isEmpty, holder.view.document === doc else { failed = true; return }
            let oldCount = doc.pageCount
            for (_, page) in additions { doc.insert(page, at: doc.pageCount) }
            holder.view.layoutDocumentView()
            let written = withExtendedLifetime(additions) { PDFDocumentStore.writeAtomically(doc, to: activeURL) }
            if written {
                holders.append(contentsOf: additions.map { $0.0 })
                if sourceURL != activeURL { try? FileManager.default.removeItem(at: sourceURL) }
                refreshPages()
                if let firstNew = doc.page(at: oldCount) { holder.view.go(to: firstNew) }
            } else {
                while doc.pageCount > oldCount { doc.removePage(at: doc.pageCount - 1) }
                refreshPages()
                failed = true
            }
        }
    }

    func addPickedImages(_ items: [PhotosPickerItem]) {
        guard !items.isEmpty else { return }
        working = true
        Task { @MainActor in
            var missed = 0
            for item in items {
                let data: Data? = try? await item.loadTransferable(type: Data.self)
                guard let data, let image = UIImage(data: data) else { missed += 1; continue }
                let pdf: Data? = await runInBackground {
                    PDFFileBuilder.pageData(Page(image).render())
                }
                guard let pdf, let source = PDFDocument(data: pdf), let page = source.page(at: 0),
                      let doc = holder.view.document else { missed += 1; continue }
                holders.append(source)
                doc.insert(page, at: doc.pageCount)
            }
            picked = []
            save()
            working = false
            if missed > 0 { notice = AppLanguage.format("add.fail.n", missed) }
        }
    }

    func editPage(_ page: PDFPage) {
        guard let doc = holder.view.document else { return }
        holder.view.go(to: page)
        let box = page.bounds(for: .mediaBox)
        let turned = page.rotation % 180 != 0
        let size = turned ? CGSize(width: box.height, height: box.width) : box.size
        let scale = min(3, 4200 / max(size.width, size.height, 1))
        let rendered = page.thumbnail(of: CGSize(width: size.width * scale, height: size.height * scale), for: .mediaBox)
        var editable = Page(existing: upright(rendered))
        editable.curved = bookMode
        editing = EditTarget(source: page, edit: editable, number: doc.index(for: page) + 1)
    }

    func rotate(_ page: PDFPage, clockwise: Bool = true) {
        page.rotation = (page.rotation + (clockwise ? 90 : 270)) % 360
        save()
        holder.view.go(to: page)
        holder.view.fit()
    }

    func reorder(_ pages: [PDFPage]) {
        guard let doc = holder.view.document, !pages.isEmpty, pages.count == doc.pageCount,
              Set(pages.map(ObjectIdentifier.init)).count == doc.pageCount,
              Set(pages.map(ObjectIdentifier.init)) == Set((0..<doc.pageCount).compactMap { doc.page(at: $0) }.map(ObjectIdentifier.init)) else { return }
        let visiblePage = holder.view.currentPage
        let visiblePageID = visiblePage.map(ObjectIdentifier.init)
        let before = pageList, index = currentPageIndex
        while doc.pageCount > 0 { doc.removePage(at: doc.pageCount - 1) }
        for page in pages { doc.insert(page, at: doc.pageCount) }
        save()
        lastOrder = before
        lastIndex = index
        selectedPages = selectedPages.intersection(Set(pages.map(ObjectIdentifier.init)))
        if let visiblePageID, let currentPage = pages.first(where: { ObjectIdentifier($0) == visiblePageID }) {
            holder.view.go(to: currentPage)
        } else if let first = pages.first {
            holder.view.go(to: first)
        }
    }

    func requestDelete(_ page: PDFPage) {
        pendingDelete = page
        deleteConfirmation = true
    }

    func removeSelectedPages() {
        guard let document = holder.view.document else { return }
        let selected = pageList.filter { selectedPages.contains(ObjectIdentifier($0)) }
        guard document.pageCount - selected.count >= 1 else {
            notice = AppLanguage.text("keep.one.page")
            return
        }
        let currentID = holder.view.currentPage.map(ObjectIdentifier.init)
        let remaining = pageList.filter { !selectedPages.contains(ObjectIdentifier($0)) }
        reorder(remaining)
        selectedPages.removeAll()
        if let currentID, let kept = remaining.first(where: { ObjectIdentifier($0) == currentID }) {
            holder.view.go(to: kept)
        }
        save()
    }

    func remove(_ page: PDFPage) {
        defer { pendingDelete = nil }
        guard let doc = holder.view.document, doc.index(for: page) != NSNotFound else { return }
        selectedPages.remove(ObjectIdentifier(page))
        guard doc.pageCount > 1 else {
            notice = AppLanguage.text("keep.one.page")
            return
        }
        let oldIndex = doc.index(for: page)
        let before = pageList
        doc.removePage(at: oldIndex)
        save()
        lastOrder = before
        lastIndex = oldIndex
        if let next = doc.page(at: min(oldIndex, doc.pageCount - 1)) { holder.view.go(to: next) }
        refreshPages()
    }

    /// Впечатывает подпись внизу текущей страницы. Текст страницы остаётся текстом.
    func sign(_ signature: UIImage, _ position: CGFloat) {
        guard let doc = holder.view.document, let page = holder.view.currentPage else { return }
        let box = page.bounds(for: .mediaBox)
        let turned = page.rotation % 180 != 0
        let bounds = CGRect(origin: .zero, size: turned ? CGSize(width: box.height, height: box.width) : box.size)
        let data = UIGraphicsPDFRenderer(bounds: bounds).pdfData { context in
            context.beginPage()
            let cg = context.cgContext
            cg.saveGState()
            cg.translateBy(x: 0, y: bounds.height)
            cg.scaleBy(x: 1, y: -1)
            page.draw(with: .mediaBox, to: cg)
            cg.restoreGState()
            let width = bounds.width * 0.3
            let height = width * signature.size.height / max(1, signature.size.width)
            let margin = bounds.width * 0.07
            signature.draw(in: CGRect(x: margin + (bounds.width - width - margin * 2) * position,
                                      y: bounds.height - height - margin, width: width, height: height))
        }
        guard let source = PDFDocument(data: data), let signed = source.page(at: 0) else { failed = true; return }
        holders.append(source)
        let index = doc.index(for: page)
        doc.removePage(at: index)
        doc.insert(signed, at: index)
        save()
        holder.view.go(to: signed)
    }

    func refreshPages() {
        guard let doc = holder.view.document else { return }
        pageList = (0..<doc.pageCount).compactMap { doc.page(at: $0) }
    }

    func replace(_ old: PDFPage, with edit: Page) {
        working = true
        Task { @MainActor in
            defer { working = false }
            let pdf: Data? = await runInBackground { PDFFileBuilder.pageData(edit.render()) }
            guard let pdf, let source = PDFDocument(data: pdf), let page = source.page(at: 0),
                  let doc = holder.view.document else { failed = true; return }
            let index = doc.index(for: old)
            guard index != NSNotFound else { failed = true; return }
            holders.append(source)
            doc.removePage(at: index)
            doc.insert(page, at: index)
            save()
            holder.view.go(to: page)
        }
    }

    func recognizeQR() {
        guard !working, let page = holder.view.currentPage, let snapshot = page.dataRepresentation else { return }
        working = true
        Task { @MainActor in
            defer { working = false }
            let result: [String]? = await runInBackground {
                guard let source = PDFDocument(data: snapshot), let page = source.page(at: 0),
                      let image = page.thumbnail(of: CGSize(width: 2800, height: 2800), for: .cropBox).cgImage else { return nil }
                let request = VNDetectBarcodesRequest()
                request.symbologies = [.qr]
                do { try VNImageRequestHandler(cgImage: image).perform([request]) }
                catch { return nil }
                var seen = Set<String>()
                return (request.results ?? []).compactMap { $0.payloadStringValue }
                    .filter { seen.insert($0).inserted }
            }
            guard let result else { notice = AppLanguage.text("qr.fail"); return }
            if result.isEmpty { notice = AppLanguage.text("qr.none") }
            else { qrResult = QRPageResult(values: result) }
        }
    }

    func recognize() {
        guard !working, let doc = holder.view.document, let snapshot = doc.dataRepresentation() else { return }
        let visibleIndex = currentPageIndex
        working = true
        Task { @MainActor in
            let result = await runInBackground { PDFTextLayerBuilder.build(snapshot) }
            defer { working = false }
            guard let result else { notice = AppLanguage.text("ocr.fail"); return }
            if result.changed {
                guard let updated = PDFDocument(data: result.data), updated.pageCount == doc.pageCount else {
                    notice = AppLanguage.text("ocr.fail"); return
                }
                holders.append(updated)
                holder.view.document = updated
                selectedPages.removeAll()
                save()
                if let page = updated.page(at: min(visibleIndex, updated.pageCount - 1)) { holder.view.go(to: page) }
                holder.view.fit()
            }
            if !result.text.isEmpty {
                let warning = result.errors > 0 ? AppLanguage.format("ocr.partial", result.errors) : nil
                recognized = RecognizedText(value: result.text, warning: warning, pdf: result.data)
            } else {
                notice = result.errors > 0 ? AppLanguage.text("ocr.fail") : AppLanguage.text("ocr.none")
            }
        }
    }

    func duplicateCurrentPage() {
        guard let page = holder.view.currentPage else { return }
        duplicate(page)
    }

    func duplicate(_ page: PDFPage) {
        guard let doc = holder.view.document,
              let data = page.dataRepresentation, let copyDocument = PDFDocument(data: data),
              let copy = copyDocument.page(at: 0) else { return }
        let index = doc.index(for: page)
        holders.append(copyDocument)
        doc.insert(copy, at: index + 1)
        save()
        if let inserted = doc.page(at: index + 1) { holder.view.go(to: inserted) }
    }

    func mergePDFs(_ urls: [URL]) {
        guard urls.count >= 2 else { notice = AppLanguage.text("pick.two"); return }
        working = true
        let destination = freeURL("\(AppLanguage.text("f.merged")) \(stamp())")
        Task { @MainActor in
            let success = await runInBackground { PDFDocumentStore.merge(urls, to: destination) }
            working = false
            notice = success ? AppLanguage.format("merged.ok", destination.lastPathComponent) : AppLanguage.text("merge.error.title")
        }
    }

    func duplicate() { duplicateCurrentPage() }

    func exportCurrentPage() {
        guard let doc = holder.view.document, let page = holder.view.currentPage else { return }
        let index = doc.index(for: page) + 1
        let destination = freeURL("\(currentFileName) — \(AppLanguage.format("page.number", index))")
        guard PDFDocumentStore.exportPage(page, to: destination) else { failed = true; return }
        notice = AppLanguage.format("page.saved", destination.lastPathComponent)
    }

    func save() {
        lastOrder = []
        holder.view.layoutDocumentView()
        guard let document = holder.view.document else { return }
        refreshPages()
        if !PDFDocumentStore.writeAtomically(document, to: activeURL) { failed = true }
    }
}

/// nil — ошибка распознавания, пустая строка — текста нет.
func readText(_ image: UIImage) -> String? {
    guard let cgImage = image.cgImage else { return nil }
    let request = VNRecognizeTextRequest()
    request.recognitionLevel = .accurate
    request.recognitionLanguages = ["ru-RU", "en-US"]
    request.usesLanguageCorrection = true
    do {
        try VNImageRequestHandler(cgImage: cgImage).perform([request])
    } catch {
        return nil
    }
    return (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }.joined(separator: "\n")
}

struct QRPageResult: Identifiable {
    let id = UUID()
    let values: [String]
}

struct QRPageSheet: View {
    let result: QRPageResult
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                ForEach(result.values, id: \.self) { value in
                    VStack(alignment: .leading, spacing: 10) {
                        Text(value).textSelection(.enabled)
                        HStack {
                            Button {
                                UIPasteboard.general.string = value
                            } label: {
                                Image(systemName: "doc.on.doc")
                            }
                            .buttonStyle(.borderless)
                            Spacer()
                            ShareLink(item: value).buttonStyle(.borderless)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
            .navigationTitle(AppLanguage.text("qr.scan"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(AppLanguage.text("done")) { dismiss() }
                }
            }
        }
    }
}

struct RecognizedText: Identifiable {
    let id = UUID()
    let value: String
    let warning: String?
    let pdf: Data
}

struct PDFSearchSheet: View {
    let document: PDFDocument?
    let select: (PDFSelection) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var results: [PDFSelection] = []
    @State private var searching = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                HStack(spacing: 10) {
                    Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                    TextField(AppLanguage.text("find"), text: $query)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .submitLabel(.search)
                        .onSubmit(runSearch)
                    if !query.isEmpty {
                        Button { query = ""; results = [] } label: { Image(systemName: "xmark.circle.fill") }
                            .accessibilityLabel(AppLanguage.text("search.clear"))
                    }
                }
                .padding(12)
                .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 13))
                .padding()

                if searching {
                    ProgressView(AppLanguage.text("search.progress")).frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if results.isEmpty {
                    ContentUnavailableView(query.isEmpty ? AppLanguage.text("find") : AppLanguage.text("no.results"),
                                           systemImage: "doc.text.magnifyingglass",
                                           description: Text(query.isEmpty ? AppLanguage.text("search.empty") : AppLanguage.text("search.try")))
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    List(Array(results.enumerated()), id: \.offset) { index, selection in
                        Button {
                            select(selection)
                            dismiss()
                        } label: {
                            VStack(alignment: .leading, spacing: 5) {
                                Text(selection.string ?? query)
                                    .foregroundStyle(.primary)
                                    .lineLimit(3)
                                if let page = selection.pages.first, let document {
                                    Text(AppLanguage.format("page.number", document.index(for: page) + 1))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                    .listStyle(.plain)
                }
            }
            .navigationTitle(AppLanguage.text("find"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(AppLanguage.text("close")) { dismiss() } }
                ToolbarItem(placement: .primaryAction) { Button(AppLanguage.text("find.button"), action: runSearch).disabled(query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || searching) }
            }
        }
        .preferredColorScheme(.dark)
    }

    private func runSearch() {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !term.isEmpty, let document else { results = []; return }
        searching = true
        Task { @MainActor in
            let found = await runInBackground { document.findString(term, withOptions: [.caseInsensitive, .diacriticInsensitive]) }
            results = found.sorted { lhs, rhs in
                let li = lhs.pages.first.map { document.index(for: $0) } ?? Int.max
                let ri = rhs.pages.first.map { document.index(for: $0) } ?? Int.max
                return li < ri
            }
            searching = false
        }
    }
}

struct PDFProtectionTarget: Identifiable {
    let id = UUID()
    let data: Data
    let filename: String
}

struct ProtectedPDFFile: FileDocument {
    static var readableContentTypes: [UTType] { [.pdf] }
    let data: Data

    init(data: Data) { self.data = data }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else {
            throw CocoaError(.fileReadCorruptFile)
        }
        self.data = data
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

struct PDFProtectionSheet: View {
    let target: PDFProtectionTarget
    @Environment(\.dismiss) private var dismiss
    @State private var password = ""
    @State private var confirmation = ""
    @State private var working = false
    @State private var failed = false
    @State private var exporting = false
    @State private var protectedFile: ProtectedPDFFile?

    private var valid: Bool {
        !password.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && password == confirmation
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    SecureField(AppLanguage.text("pdf.password"), text: $password)
                        .textContentType(.newPassword)
                    SecureField(AppLanguage.text("pdf.confirm.password"), text: $confirmation)
                        .textContentType(.newPassword)
                } footer: {
                    Text(AppLanguage.text("pdf.protect.note"))
                }
                Button(action: prepare) {
                    if working {
                        ProgressView()
                    } else {
                        Label(AppLanguage.text("save"), systemImage: "lock.doc")
                    }
                }
                .disabled(!valid || working)
            }
            .disabled(working)
            .navigationTitle(AppLanguage.text("pdf.protect"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(AppLanguage.text("cancel")) { dismiss() }.disabled(working)
                }
            }
            .fileExporter(isPresented: $exporting, document: protectedFile,
                          contentType: .pdf, defaultFilename: target.filename + "-protected") { result in
                protectedFile = nil
                switch result {
                case .success: dismiss()
                case .failure: failed = true
                }
            }
            .alert(AppLanguage.text("pdf.protect.fail"), isPresented: $failed) {
                Button(AppLanguage.text("alert.ok"), role: .cancel) {}
            }
            .interactiveDismissDisabled(working)
        }
    }

    private func prepare() {
        guard valid, !working else { return }
        let secret = password
        let snapshot = target.data
        working = true
        Task { @MainActor in
            let encrypted: Data? = await runInBackground {
                guard let source = PDFDocument(data: snapshot), !source.isLocked,
                      source.pageCount > 0,
                      let data = source.dataRepresentation(options: [
                        PDFDocumentWriteOption.userPasswordOption.rawValue: secret,
                        PDFDocumentWriteOption.ownerPasswordOption.rawValue: UUID().uuidString
                      ]),
                      let verification = PDFDocument(data: data),
                      verification.isEncrypted, verification.isLocked,
                      verification.unlock(withPassword: secret),
                      verification.pageCount == source.pageCount else { return nil }
                return data
            }
            working = false
            guard let encrypted else { failed = true; return }
            password = ""
            confirmation = ""
            protectedFile = ProtectedPDFFile(data: encrypted)
            exporting = true
        }
    }
}

enum OfficeTextExport {
    static let wordType = UTType("org.openxmlformats.wordprocessingml.document") ?? UTType(filenameExtension: "docx") ?? .data

    private static func escape(_ text: String) -> String {
        var result = ""
        for scalar in text.unicodeScalars {
            let n = scalar.value
            guard n == 9 || n == 10 || n == 13 || (32...0xD7FF).contains(n)
                || (0xE000...0xFFFD).contains(n) || (0x10000...0x10FFFF).contains(n) else { continue }
            switch n {
            case 38: result += "&amp;"
            case 60: result += "&lt;"
            case 62: result += "&gt;"
            default: result.unicodeScalars.append(scalar)
            }
        }
        return result
    }

    static func word(_ text: String) -> Data {
        let lines = text.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n").components(separatedBy: "\n")
        func paragraph(_ value: String) -> String {
            "<w:p><w:r><w:t xml:space=\"preserve\">" + escape(value) + "</w:t></w:r></w:p>"
        }
        let paragraphs: String
        if text.contains("\t") {
            let rows = lines.map { $0.components(separatedBy: "\t") }
            let count = rows.map { $0.count }.max() ?? 1
            let width = 9000 / max(1, count)
            let cols = String(repeating: "<w:gridCol w:w=\"\(width)\"/>", count: count)
            let rendered = rows.map { row in
                let cells = (0..<count).map { i in
                    "<w:tc><w:tcPr><w:tcW w:w=\"\(width)\" w:type=\"dxa\"/></w:tcPr>" + paragraph(i < row.count ? row[i] : "") + "</w:tc>"
                }.joined()
                return "<w:tr>" + cells + "</w:tr>"
            }.joined()
            paragraphs = "<w:tbl><w:tblGrid>" + cols + "</w:tblGrid>" + rendered + "</w:tbl><w:p/>"
        } else { paragraphs = lines.map(paragraph).joined() }
        let document = "<?xml version=\"1.0\" encoding=\"UTF-8\"?><w:document xmlns:w=\"http://schemas.openxmlformats.org/wordprocessingml/2006/main\"><w:body>"
            + paragraphs + "<w:sectPr><w:pgSz w:w=\"11906\" w:h=\"16838\"/><w:pgMar w:top=\"1440\" w:right=\"1440\" w:bottom=\"1440\" w:left=\"1440\"/></w:sectPr></w:body></w:document>"
        let types = "<?xml version=\"1.0\" encoding=\"UTF-8\"?><Types xmlns=\"http://schemas.openxmlformats.org/package/2006/content-types\"><Default Extension=\"rels\" ContentType=\"application/vnd.openxmlformats-package.relationships+xml\"/><Default Extension=\"xml\" ContentType=\"application/xml\"/><Override PartName=\"/word/document.xml\" ContentType=\"application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml\"/></Types>"
        let relationships = "<?xml version=\"1.0\" encoding=\"UTF-8\"?><Relationships xmlns=\"http://schemas.openxmlformats.org/package/2006/relationships\"><Relationship Id=\"rId1\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument\" Target=\"word/document.xml\"/></Relationships>"
        return storedZip([("[Content_Types].xml", types), ("_rels/.rels", relationships), ("word/document.xml", document)])
    }

    static let excelType = UTType("org.openxmlformats.spreadsheetml.sheet") ?? UTType(filenameExtension: "xlsx") ?? .data

    // A conservative export: one OCR line per row, explicit tabs delimit cells.
    // Text cells are never interpreted as formulas or numbers.
    static func excel(_ text: String) -> Data {
        let lines = text.replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
            .components(separatedBy: "\n").prefix(1_048_576)
        var rows = ""
        for (index, line) in lines.enumerated() {
            let number = index + 1
            rows += "<row r=\"\(number)\">"
            for (column, field) in line.components(separatedBy: "\t").prefix(16_384).enumerated() {
                var n = column + 1
                var letters = ""
                while n > 0 {
                    n -= 1
                    letters = String(UnicodeScalar(65 + n % 26)!) + letters
                    n /= 26
                }
                let address = letters + String(number)
                rows += "<c r=\"\(address)\" t=\"inlineStr\"><is><t xml:space=\"preserve\">" + escape(String(field.prefix(32767))) + "</t></is></c>"
            }
            rows += "</row>"
        }
        let sheet = "<?xml version=\"1.0\" encoding=\"UTF-8\"?><worksheet xmlns=\"http://schemas.openxmlformats.org/spreadsheetml/2006/main\"><sheetFormatPr defaultColWidth=\"22\" defaultRowHeight=\"17\"/><sheetData>" + rows + "</sheetData></worksheet>"
        let types = "<?xml version=\"1.0\" encoding=\"UTF-8\"?><Types xmlns=\"http://schemas.openxmlformats.org/package/2006/content-types\"><Default Extension=\"rels\" ContentType=\"application/vnd.openxmlformats-package.relationships+xml\"/><Default Extension=\"xml\" ContentType=\"application/xml\"/><Override PartName=\"/xl/workbook.xml\" ContentType=\"application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml\"/><Override PartName=\"/xl/worksheets/sheet1.xml\" ContentType=\"application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml\"/></Types>"
        let root = "<?xml version=\"1.0\" encoding=\"UTF-8\"?><Relationships xmlns=\"http://schemas.openxmlformats.org/package/2006/relationships\"><Relationship Id=\"rId1\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument\" Target=\"xl/workbook.xml\"/></Relationships>"
        let workbook = "<?xml version=\"1.0\" encoding=\"UTF-8\"?><workbook xmlns=\"http://schemas.openxmlformats.org/spreadsheetml/2006/main\" xmlns:r=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships\"><sheets><sheet name=\"OCR\" sheetId=\"1\" r:id=\"rId1\"/></sheets></workbook>"
        let relationships = "<?xml version=\"1.0\" encoding=\"UTF-8\"?><Relationships xmlns=\"http://schemas.openxmlformats.org/package/2006/relationships\"><Relationship Id=\"rId1\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet\" Target=\"worksheets/sheet1.xml\"/></Relationships>"
        return storedZip([("[Content_Types].xml", types), ("_rels/.rels", root), ("xl/workbook.xml", workbook), ("xl/_rels/workbook.xml.rels", relationships), ("xl/worksheets/sheet1.xml", sheet)])
    }

    static let powerPointType = UTType("org.openxmlformats.presentationml.presentation") ?? UTType(filenameExtension: "pptx") ?? .data

    // Editable text slides, not a visual reproduction of the scanned layout.
    static func powerPoint(_ text: String) -> Data {
        let p = "http://schemas.openxmlformats.org/presentationml/2006/main"
        let a = "http://schemas.openxmlformats.org/drawingml/2006/main"
        let r = "http://schemas.openxmlformats.org/officeDocument/2006/relationships"
        let relNS = "http://schemas.openxmlformats.org/package/2006/relationships"
        let ctNS = "http://schemas.openxmlformats.org/package/2006/content-types"
        let xml = "<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?>"
        let namespaces = " xmlns:p=\"\(p)\" xmlns:a=\"\(a)\" xmlns:r=\"\(r)\""
        func relationships(_ items: [(String, String, String)]) -> String {
            xml + "<Relationships xmlns=\"\(relNS)\">" + items.map {
                "<Relationship Id=\"\($0.0)\" Type=\"\(r)/\($0.1)\" Target=\"\($0.2)\"/>"
            }.joined() + "</Relationships>"
        }
        let group = "<p:nvGrpSpPr><p:cNvPr id=\"1\" name=\"\"/><p:cNvGrpSpPr/><p:nvPr/></p:nvGrpSpPr><p:grpSpPr><a:xfrm><a:off x=\"0\" y=\"0\"/><a:ext cx=\"0\" cy=\"0\"/><a:chOff x=\"0\" y=\"0\"/><a:chExt cx=\"0\" cy=\"0\"/></a:xfrm></p:grpSpPr>"
        let mapping = "<p:clrMap accent1=\"accent1\" accent2=\"accent2\" accent3=\"accent3\" accent4=\"accent4\" accent5=\"accent5\" accent6=\"accent6\" bg1=\"lt1\" bg2=\"lt2\" folHlink=\"folHlink\" hlink=\"hlink\" tx1=\"dk1\" tx2=\"dk2\"/>"
        let override = "<p:clrMapOvr><a:masterClrMapping/></p:clrMapOvr>"
        let master = xml + "<p:sldMaster\(namespaces)><p:cSld><p:spTree>\(group)</p:spTree></p:cSld>\(mapping)<p:sldLayoutIdLst><p:sldLayoutId id=\"2147483649\" r:id=\"rId1\"/></p:sldLayoutIdLst></p:sldMaster>"
        let layout = xml + "<p:sldLayout\(namespaces) type=\"blank\" preserve=\"1\"><p:cSld name=\"Blank\"><p:spTree>\(group)</p:spTree></p:cSld>\(override)</p:sldLayout>"
        let palette = [("dk1","000000"),("lt1","FFFFFF"),("dk2","243447"),("lt2","F2F2F2"),("accent1","2563EB"),("accent2","0D9488"),("accent3","D97706"),("accent4","7C3AED"),("accent5","DC2626"),("accent6","475569"),("hlink","0000FF"),("folHlink","800080")]
        let colors = palette.map { "<a:\($0.0)><a:srgbClr val=\"\($0.1)\"/></a:\($0.0)>" }.joined()
        let font = "<a:latin typeface=\"Arial\"/><a:ea typeface=\"\"/><a:cs typeface=\"\"/>"
        let solid = "<a:solidFill><a:schemeClr val=\"phClr\"/></a:solidFill>"
        let fills = String(repeating: solid, count: 3)
        let strokes = [6350, 12700, 19050].map { "<a:ln w=\"\($0)\">\(solid)<a:prstDash val=\"solid\"/></a:ln>" }.joined()
        let effects = String(repeating: "<a:effectStyle><a:effectLst/></a:effectStyle>", count: 3)
        let theme = xml + "<a:theme xmlns:a=\"\(a)\" name=\"NPS\"><a:themeElements><a:clrScheme name=\"NPS\">\(colors)</a:clrScheme><a:fontScheme name=\"Arial\"><a:majorFont>\(font)</a:majorFont><a:minorFont>\(font)</a:minorFont></a:fontScheme><a:fmtScheme name=\"NPS\"><a:fillStyleLst>\(fills)</a:fillStyleLst><a:lnStyleLst>\(strokes)</a:lnStyleLst><a:effectStyleLst>\(effects)</a:effectStyleLst><a:bgFillStyleLst>\(fills)</a:bgFillStyleLst></a:fmtScheme></a:themeElements></a:theme>"
        var lines: [String] = []
        for line in text.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n").components(separatedBy: "\n") {
            if line.isEmpty { lines.append(""); continue }
            var rest = line[...]
            while !rest.isEmpty {
                let part = rest.prefix(68)
                lines.append(String(part))
                rest = rest.dropFirst(part.count)
            }
        }
        if lines.isEmpty { lines = [""] }
        var entries: [(String, String)] = [
            ("_rels/.rels", relationships([("rId1","officeDocument","ppt/presentation.xml")])),
            ("ppt/slideMasters/slideMaster1.xml", master),
            ("ppt/slideMasters/_rels/slideMaster1.xml.rels", relationships([("rId1","slideLayout","../slideLayouts/slideLayout1.xml"),("rId2","theme","../theme/theme1.xml")])),
            ("ppt/slideLayouts/slideLayout1.xml", layout),
            ("ppt/slideLayouts/_rels/slideLayout1.xml.rels", relationships([("rId1","slideMaster","../slideMasters/slideMaster1.xml")])),
            ("ppt/theme/theme1.xml", theme)
        ]
        var ids = ""
        var presentationRels = [("rId1","slideMaster","slideMasters/slideMaster1.xml")]
        var types = [
            ("/ppt/presentation.xml","presentation.main"),
            ("/ppt/slideMasters/slideMaster1.xml","slideMaster"),
            ("/ppt/slideLayouts/slideLayout1.xml","slideLayout")
        ].map { "<Override PartName=\"\($0.0)\" ContentType=\"application/vnd.openxmlformats-officedocument.presentationml.\($0.1)+xml\"/>" }.joined()
        types += "<Override PartName=\"/ppt/theme/theme1.xml\" ContentType=\"application/vnd.openxmlformats-officedocument.theme+xml\"/>"
        for (index, start) in stride(from: 0, to: lines.count, by: 12).enumerated() {
            let n = index + 1
            let paragraphs = lines[start..<min(start + 12, lines.count)].map { line in
                "<a:p><a:r><a:rPr lang=\"ru-RU\" sz=\"2200\"><a:solidFill><a:srgbClr val=\"182230\"/></a:solidFill><a:latin typeface=\"Arial\"/></a:rPr><a:t>" + escape(line) + "</a:t></a:r></a:p>"
            }.joined()
            let shape = "<p:sp><p:nvSpPr><p:cNvPr id=\"2\" name=\"OCR\"/><p:cNvSpPr txBox=\"1\"/><p:nvPr/></p:nvSpPr><p:spPr><a:xfrm><a:off x=\"457200\" y=\"457200\"/><a:ext cx=\"11277600\" cy=\"5943600\"/></a:xfrm><a:prstGeom prst=\"rect\"><a:avLst/></a:prstGeom><a:noFill/><a:ln><a:noFill/></a:ln></p:spPr><p:txBody><a:bodyPr wrap=\"square\"><a:normAutofit/></a:bodyPr><a:lstStyle/>\(paragraphs)</p:txBody></p:sp>"
            let slide = xml + "<p:sld\(namespaces)><p:cSld><p:bg><p:bgPr><a:solidFill><a:srgbClr val=\"FFFFFF\"/></a:solidFill><a:effectLst/></p:bgPr></p:bg><p:spTree>\(group)\(shape)</p:spTree></p:cSld>\(override)</p:sld>"
            entries.append(("ppt/slides/slide\(n).xml", slide))
            entries.append(("ppt/slides/_rels/slide\(n).xml.rels", relationships([("rId1","slideLayout","../slideLayouts/slideLayout1.xml")])))
            ids += "<p:sldId id=\"\(255+n)\" r:id=\"rId\(n+1)\"/>"
            presentationRels.append(("rId\(n+1)","slide","slides/slide\(n).xml"))
            types += "<Override PartName=\"/ppt/slides/slide\(n).xml\" ContentType=\"application/vnd.openxmlformats-officedocument.presentationml.slide+xml\"/>"
        }
        entries.append(("ppt/presentation.xml", xml + "<p:presentation\(namespaces)><p:sldMasterIdLst><p:sldMasterId id=\"2147483648\" r:id=\"rId1\"/></p:sldMasterIdLst><p:sldIdLst>\(ids)</p:sldIdLst><p:sldSz cx=\"12192000\" cy=\"6858000\"/><p:notesSz cx=\"6858000\" cy=\"9144000\"/></p:presentation>"))
        entries.append(("ppt/_rels/presentation.xml.rels", relationships(presentationRels)))
        entries.append(("[Content_Types].xml", xml + "<Types xmlns=\"\(ctNS)\"><Default Extension=\"rels\" ContentType=\"application/vnd.openxmlformats-package.relationships+xml\"/><Default Extension=\"xml\" ContentType=\"application/xml\"/>\(types)</Types>"))
        return storedZip(entries)
    }

    private static func storedZip(_ entries: [(String, String)]) -> Data {
        func u16(_ value: UInt16, _ output: inout Data) {
            output.append(UInt8(truncatingIfNeeded: value))
            output.append(UInt8(truncatingIfNeeded: value >> 8))
        }
        func u32(_ value: UInt32, _ output: inout Data) {
            u16(UInt16(truncatingIfNeeded: value), &output)
            u16(UInt16(truncatingIfNeeded: value >> 16), &output)
        }
        func crc32(_ data: Data) -> UInt32 {
            var crc: UInt32 = 0xffffffff
            for byte in data {
                crc ^= UInt32(byte)
                for _ in 0..<8 { crc = (crc >> 1) ^ ((crc & 1) == 1 ? 0xedb88320 : 0) }
            }
            return crc ^ 0xffffffff
        }
        var archive = Data()
        var central = Data()
        for (name, text) in entries {
            let filename = Data(name.utf8)
            let bytes = Data(text.utf8)
            let checksum = crc32(bytes)
            let size = UInt32(bytes.count)
            let offset = UInt32(archive.count)
            u32(0x04034b50, &archive)
            for field in [20, 0, 0, 0, 33] as [UInt16] { u16(field, &archive) }
            for field in [checksum, size, size] { u32(field, &archive) }
            u16(UInt16(filename.count), &archive); u16(0, &archive)
            archive.append(filename); archive.append(bytes)

            u32(0x02014b50, &central)
            for field in [20, 20, 0, 0, 0, 33] as [UInt16] { u16(field, &central) }
            for field in [checksum, size, size] { u32(field, &central) }
            u16(UInt16(filename.count), &central)
            for _ in 0..<4 { u16(0, &central) }
            u32(0, &central); u32(offset, &central)
            central.append(filename)
        }
        let start = UInt32(archive.count)
        let length = UInt32(central.count)
        archive.append(central)
        u32(0x06054b50, &archive)
        u16(0, &archive); u16(0, &archive)
        u16(UInt16(entries.count), &archive); u16(UInt16(entries.count), &archive)
        u32(length, &archive); u32(start, &archive); u16(0, &archive)
        return archive
    }
}

struct OCRTextFile: FileDocument {
    static var readableContentTypes: [UTType] { [.plainText] }
    let text: String

    init(text: String) { self.text = text }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents,
              let value = String(data: data, encoding: .utf8) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        text = value
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: Data(text.utf8))
    }
}

struct OCROfficeFile: FileDocument {
    static var readableContentTypes: [UTType] { [OfficeTextExport.wordType, OfficeTextExport.excelType, OfficeTextExport.powerPointType, .plainText, .pdf] }
    let data: Data
    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else { throw CocoaError(.fileReadCorruptFile) }
        self.data = data
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

struct PageItem: Identifiable {
    let id = UUID()
    let page: PDFPage
    let image: UIImage
}

/// Local press-and-drag strip. Ordinary swipes still scroll horizontally.
struct PageFilmstrip: UIViewControllerRepresentable {
    let pages: [PDFPage]
    let currentIndex: Int
    let enabled: Bool
    let open: (Int) -> Void
    let reorder: ([PDFPage]) -> Void
    let delete: (PDFPage) -> Void

    func makeUIViewController(context: Context) -> PageStripController {
        let controller = PageStripController()
        controller.configure(self)
        return controller
    }
    func updateUIViewController(_ controller: PageStripController, context: Context) {
        controller.configure(self)
    }
}

final class PageStripController: UIViewController, UICollectionViewDataSource,
                                 UICollectionViewDelegate {
    private var model: PageFilmstrip?
    private var pages: [PDFPage] = []
    private var dragging = false
    private var trashHighlighted = false
    private var selectedID: ObjectIdentifier?
    private let trash = UILabel()
    private lazy var collection: UICollectionView = {
        let layout = UICollectionViewFlowLayout()
        layout.scrollDirection = .horizontal
        layout.itemSize = CGSize(width: 86, height: 126)
        layout.minimumLineSpacing = 10
        layout.sectionInset = UIEdgeInsets(top: 4, left: 14, bottom: 4, right: 14)
        let collection = UICollectionView(frame: .zero, collectionViewLayout: layout)
        collection.backgroundColor = .clear
        collection.showsHorizontalScrollIndicator = false
        collection.alwaysBounceHorizontal = true
        collection.dragInteractionEnabled = false
        collection.dataSource = self
        collection.delegate = self
        collection.register(UICollectionViewCell.self, forCellWithReuseIdentifier: "page")
        return collection
    }()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear
        collection.translatesAutoresizingMaskIntoConstraints = false
        trash.translatesAutoresizingMaskIntoConstraints = false
        trash.accessibilityIdentifier = "page-bin"
        trash.isAccessibilityElement = true
        trash.numberOfLines = 2
        trash.textAlignment = .center
        trash.font = .preferredFont(forTextStyle: .caption1)
        trash.adjustsFontForContentSizeCategory = true
        trash.layer.cornerRadius = 10
        trash.clipsToBounds = true
        trash.isUserInteractionEnabled = true
        let hold = UILongPressGestureRecognizer(target: self, action: #selector(holdPage(_:)))
        hold.minimumPressDuration = 0.34
        hold.allowableMovement = 18
        hold.cancelsTouchesInView = true
        view.addGestureRecognizer(hold)
        view.addSubview(collection)
        view.addSubview(trash)
        NSLayoutConstraint.activate([
            collection.topAnchor.constraint(equalTo: view.topAnchor),
            collection.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            collection.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            collection.heightAnchor.constraint(equalToConstant: 134),
            trash.topAnchor.constraint(equalTo: collection.bottomAnchor, constant: 2),
            trash.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
            trash.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24),
            trash.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -4)
        ])
        updateTrash()
    }

    func configure(_ value: PageFilmstrip) {
        loadViewIfNeeded()
        let nextID = value.pages.indices.contains(value.currentIndex)
            ? ObjectIdentifier(value.pages[value.currentIndex]) : nil
        let changed = pages.map(ObjectIdentifier.init) != value.pages.map(ObjectIdentifier.init)
        let visibleChanged = nextID != selectedID
        model = value
        if dragging && (!value.enabled || changed) { finishLift() }
        if !dragging {
            pages = value.pages
            selectedID = nextID
            // Reconfigure visible thumbnails too: rotation can change without page identity changing.
            collection.reloadData()
            if (changed || visibleChanged) && pages.indices.contains(value.currentIndex) {
                collection.scrollToItem(at: IndexPath(item: value.currentIndex, section: 0), at: .centeredHorizontally, animated: true)
            }
        }
        updateTrash()
    }

    private func updateTrash() {
        if dragging {
            trash.text = pages.count > 1 ? "🗑  " + AppLanguage.text("delete") : AppLanguage.text("keep.one.page")
            trash.textColor = .systemRed
            trash.backgroundColor = .systemRed.withAlphaComponent(trashHighlighted ? 0.85 : 0.18)
            if trashHighlighted { trash.textColor = .white }
        } else {
            trash.text = AppLanguage.text("pages.drag.hint")
            trash.textColor = .secondaryLabel
            trash.backgroundColor = .clear
        }
        trash.accessibilityLabel = AppLanguage.text("delete")
    }

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int { pages.count }
    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "page", for: indexPath)
        let page = pages[indexPath.item]
        let current = ObjectIdentifier(page) == selectedID
        cell.contentConfiguration = UIHostingConfiguration {
            VStack(spacing: 4) {
                PageThumbnail(page: page, rotation: page.rotation)
                    .id(ObjectIdentifier(page))
                    .padding(2)
                    .background(RoundedRectangle(cornerRadius: 6).fill(current ? Color.cyan.opacity(0.15) : Color.clear))
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(current ? Color.cyan : Color.secondary.opacity(0.25), lineWidth: current ? 2 : 1))
                Text("\(indexPath.item + 1)").font(.caption2.monospacedDigit()).foregroundStyle(current ? Color.cyan : Color.secondary)
            }
        }.margins(.all, 0)
        cell.accessibilityIdentifier = "page-" + String(indexPath.item + 1)
        cell.alpha = dragging && indexPath.item == originIndex ? 0.2 : 1
        cell.isAccessibilityElement = true
        cell.accessibilityLabel = AppLanguage.format("page.number", indexPath.item + 1)
        cell.accessibilityTraits = current ? [.button, .selected] : [.button]
        cell.accessibilityHint = AppLanguage.text("pages.drag.hint")
        cell.accessibilityCustomActions = [
            UIAccessibilityCustomAction(name: AppLanguage.text("pages.move.before")) { [weak self, weak page] _ in
                guard let self, let page, let i = self.pages.firstIndex(where: { $0 === page }), i > 0 else { return false }
                self.movePage(from: i, to: i - 1); return true
            },
            UIAccessibilityCustomAction(name: AppLanguage.text("pages.move.after")) { [weak self, weak page] _ in
                guard let self, let page, let i = self.pages.firstIndex(where: { $0 === page }), i + 1 < self.pages.count else { return false }
                self.movePage(from: i, to: i + 1); return true
            },
            UIAccessibilityCustomAction(name: AppLanguage.text("delete")) { [weak self, weak page] _ in
                guard let self, let page, self.pages.count > 1 else { return false }
                self.model?.delete(page); return true
            }
        ]
        return cell
    }
    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        guard !dragging, model?.enabled == true else { return }
        model?.open(indexPath.item)
    }
    // Work in strip coordinates, independent of scrolling offsets. A drop uses
    // the final page slot rather than UIKit's ambiguous "insert before" index.
    private var originIndex: Int?
    private var floatingPage: UIView?
    private var finger = CGPoint.zero
    private var edgeTimer: Timer?
    private let marker = UIView()

    private func destination(at point: CGPoint) -> Int? {
        guard collection.frame.contains(point), !pages.isEmpty else { return nil }
        let p = collection.convert(point, from: view)
        if let item = collection.indexPathForItem(at: p) { return item.item }
        return collection.indexPathsForVisibleItems.min { a,b in
            let x = collection.layoutAttributesForItem(at: a)?.center.x ?? 0
            let y = collection.layoutAttributesForItem(at: b)?.center.x ?? 0
            return abs(x-p.x) < abs(y-p.x)
        }?.item
    }

    private func updateLift() {
        let overTrash = pages.count > 1 && trash.frame.contains(finger)
        if overTrash != trashHighlighted {
            trashHighlighted = overTrash
            updateTrash()
            UISelectionFeedbackGenerator().selectionChanged()
        }
        floatingPage?.center = CGPoint(x: finger.x, y: finger.y - (overTrash ? 52 : 20))
        floatingPage?.alpha = overTrash ? 0.6 : 0.93
        marker.isHidden = true
        for path in collection.indexPathsForVisibleItems {
            collection.cellForItem(at: path)?.alpha = path.item == originIndex ? 0.2 : 1
        }
        guard let source = originIndex, let dest = destination(at: finger), dest != source,
              let layout = collection.layoutAttributesForItem(at: IndexPath(item: dest, section: 0)) else { return }
        let rect = view.convert(layout.frame, from: collection)
        let x = dest < source ? rect.minX - 6 : rect.maxX + 2
        marker.frame = CGRect(x: x, y: rect.minY, width: 4, height: rect.height)
        marker.isHidden = false
    }

    private func scrollAtEdge() {
        guard dragging, collection.frame.contains(finger) else { return }
        let inset: CGFloat = 38
        let speed = max(0, finger.x - collection.frame.maxX + inset) - max(0, inset - finger.x)
        guard speed != 0 else { return }
        let limit = max(0,collection.contentSize.width-collection.bounds.width)
        let next = min(limit,max(0,collection.contentOffset.x + speed*0.42))
        guard next != collection.contentOffset.x else { return }
        collection.setContentOffset(CGPoint(x: next,y: 0), animated: false)
        collection.layoutIfNeeded()
        updateLift()
    }

    private func finishLift() {
        edgeTimer?.invalidate()
        edgeTimer = nil
        marker.removeFromSuperview()
        floatingPage?.removeFromSuperview()
        floatingPage = nil
        originIndex = nil
        dragging = false
        collection.isScrollEnabled = true
        trashHighlighted = false
        for cell in collection.visibleCells { cell.alpha = 1 }
        updateTrash()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        finishLift()
    }

    @objc private func holdPage(_ recognizer: UILongPressGestureRecognizer) {
        finger = recognizer.location(in: view)
        switch recognizer.state {
        case .began:
            guard model?.enabled == true, pages.count > 1,
                  let path = collection.indexPathForItem(at: recognizer.location(in: collection)),
                  let cell = collection.cellForItem(at: path) else { return }
            dragging = true
            collection.isScrollEnabled = false
            originIndex = path.item
            let lift = cell.snapshotView(afterScreenUpdates: false) ?? UIView(frame: cell.bounds)
            lift.isUserInteractionEnabled = false
            lift.layer.shadowOpacity = 0.4
            lift.layer.shadowRadius = 9
            lift.layer.shadowOffset = CGSize(width: 0,height: 3)
            lift.transform = CGAffineTransform(scaleX: 1.07,y: 1.07)
            marker.backgroundColor = .systemCyan
            marker.layer.cornerRadius = 2
            view.addSubview(marker)
            view.addSubview(lift)
            floatingPage = lift
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            updateTrash()
            updateLift()
            let timer = Timer(timeInterval: 1.0/30, repeats: true) { [weak self] _ in
                Task { @MainActor in self?.scrollAtEdge() }
            }
            edgeTimer = timer
            RunLoop.main.add(timer, forMode: .common)
        case .changed:
            if dragging { updateLift() }
        case .ended:
            guard let source = originIndex else { return }
            let dest = destination(at: finger)
            let deleting = trash.frame.contains(finger)
            finishLift()
            guard model?.enabled == true, pages.indices.contains(source) else { return }
            if deleting && pages.count > 1 {
                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                model?.delete(pages[source])
            } else if let dest {
                movePage(from: source, to: dest)
            }
        case .failed, .cancelled: finishLift()
        default: break
        }
    }

    private func movePage(from source: Int, to destination: Int) {
        guard model?.enabled == true, source != destination, pages.indices.contains(source),
              pages.indices.contains(destination) else { return }
        var result = pages
        let lifted = result.remove(at: source)
        result.insert(lifted, at: destination)
        // Commit before refreshing the thumbnails so SwiftUI can't replay the old order.
        model?.reorder(result)
        UISelectionFeedbackGenerator().selectionChanged()
    }

}

private struct FileRowFramesKey: PreferenceKey {
    static var defaultValue: [URL: CGRect] = [:]
    static func reduce(value: inout [URL: CGRect], nextValue: () -> [URL: CGRect]) {
        value.merge(nextValue(), uniquingKeysWith: { _, new in new })
    }
}

/// One-finger paint selection. Begin sideways on a row, then sweep vertically.
/// A vertical start is left to the List's normal scrolling recognizer.
private struct FileSweepGesture: UIViewRepresentable {
    let enabled: Bool
    let canBegin: (CGPoint) -> Bool
    let canBeginVertical: (CGPoint) -> Bool
    let changed: (CGPoint, Bool) -> Void
    let ended: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }
    func makeUIView(context: Context) -> SweepAttachmentView {
        let view = SweepAttachmentView()
        view.isUserInteractionEnabled = false
        view.windowChanged = { [weak coordinator = context.coordinator] view in coordinator?.attach(to: view) }
        context.coordinator.reference = view
        return view
    }
    func updateUIView(_ view: SweepAttachmentView, context: Context) {
        context.coordinator.model = self
        context.coordinator.attach(to: view)
        context.coordinator.pan.isEnabled = enabled
    }
    static func dismantleUIView(_ view: SweepAttachmentView, coordinator: Coordinator) { coordinator.detach() }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var model: FileSweepGesture
        weak var reference: UIView?
        weak var attachedWindow: UIWindow?
        weak var scrolling: UIScrollView?
        var scrollingWasEnabled = true
        var displayLink: CADisplayLink?
        var lastPoint: CGPoint = .zero
        var active = false
        lazy var pan: UIPanGestureRecognizer = {
            let recognizer = UIPanGestureRecognizer(target: self, action: #selector(handle(_:)))
            recognizer.minimumNumberOfTouches = 1
            recognizer.maximumNumberOfTouches = 1
            recognizer.delegate = self
            recognizer.cancelsTouchesInView = true
            return recognizer
        }()
        init(_ model: FileSweepGesture) { self.model = model }
        func attach(to view: UIView) {
            reference = view
            guard let window = view.window else {
                if attachedWindow != nil { detach() }
                return
            }
            if attachedWindow !== window {
                detach(); attachedWindow = window; window.addGestureRecognizer(pan)
            }
            pan.isEnabled = model.enabled
        }
        func detach() {
            finish()
            attachedWindow?.removeGestureRecognizer(pan)
            attachedWindow = nil
        }
        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            guard model.enabled, let view = reference, let window = attachedWindow,
                  view.window === window else { return false }
            // Do not intercept touches in settings, alerts or other presented sheets.
            var responder: UIResponder? = view
            while let current = responder {
                if let controller = current as? UIViewController, controller.presentedViewController != nil { return false }
                if let ancestor = current as? UIView, ancestor.isHidden || ancestor.alpha < 0.01 { return false }
                responder = current.next
            }
            return view.convert(view.bounds, to: window).contains(touch.location(in: window))
        }
        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            guard model.enabled, let window = attachedWindow else { return false }
            let velocity = pan.velocity(in: window)
            let point = pan.location(in: window)
            return model.canBegin(point) && (abs(velocity.x) > abs(velocity.y) || model.canBeginVertical(point))
        }
        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                               shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool { true }
        @objc func handle(_ recognizer: UIPanGestureRecognizer) {
            guard let window = attachedWindow else { return }
            lastPoint = recognizer.location(in: window)
            switch recognizer.state {
            case .began:
                active = true
                var target = window.hitTest(lastPoint, with: nil)
                while let view = target {
                    if let scroll = view as? UIScrollView { scrolling = scroll; break }
                    target = view.superview
                }
                if let scroll = scrolling {
                    scrollingWasEnabled = scroll.isScrollEnabled
                    scroll.isScrollEnabled = false
                }
                model.changed(lastPoint, true)
                UISelectionFeedbackGenerator().selectionChanged()
                let link = CADisplayLink(target: self, selector: #selector(tick(_:)))
                link.add(to: .main, forMode: .common)
                displayLink = link
            case .changed:
                model.changed(lastPoint, false)
            case .ended, .cancelled, .failed:
                finish()
            default: break
            }
        }
        @objc func tick(_ link: CADisplayLink) {
            guard active, let scroll = scrolling, let window = attachedWindow, let reference else { return }
            let viewport = scroll.convert(scroll.bounds, to: window).intersection(reference.convert(reference.bounds, to: window))
            guard !viewport.isNull, viewport.height > 0 else { return }
            let band: CGFloat = min(64, viewport.height / 4)
            let top = viewport.minY + scroll.adjustedContentInset.top
            let bottom = viewport.maxY - scroll.adjustedContentInset.bottom
            var speed: CGFloat = 0
            if lastPoint.y < top + band { speed = -min(1, max(0, (top + band - lastPoint.y) / band)) * 420 }
            else if lastPoint.y > bottom - band { speed = min(1, max(0, (lastPoint.y - bottom + band) / band)) * 420 }
            if speed == 0 { return }
            let dt = CGFloat(max(0, min(0.05, link.targetTimestamp - link.timestamp)))
            let low = -scroll.adjustedContentInset.top
            let high = max(low, scroll.contentSize.height - scroll.bounds.height + scroll.adjustedContentInset.bottom)
            let y = min(high, max(low, scroll.contentOffset.y + speed * dt))
            if abs(y - scroll.contentOffset.y) > 0.1 {
                scroll.setContentOffset(CGPoint(x: scroll.contentOffset.x, y: y), animated: false)
                scroll.layoutIfNeeded()
                model.changed(lastPoint, false)
            }
        }
        func finish() {
            displayLink?.invalidate(); displayLink = nil
            if let scroll = scrolling { scroll.isScrollEnabled = scrollingWasEnabled }
            scrolling = nil
            if active { active = false; model.ended() }
        }
    }
}

private final class SweepAttachmentView: UIView {
    var windowChanged: ((SweepAttachmentView) -> Void)?
    override func didMoveToWindow() { super.didMoveToWindow(); windowChanged?(self) }
}


/// Текст документа для поиска: готовый текстовый слой или OCR для сканов.
func indexedText(_ url: URL) -> String {
    let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
    let version = Int(fileDate(url, .contentModificationDateKey).timeIntervalSince1970)
    let size = (try? url.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0
    let name = url.deletingPathExtension().lastPathComponent
    let cache = caches.appendingPathComponent("\(name.prefix(60))-\(version)-\(size).txt")
    if let saved = try? String(contentsOf: cache, encoding: .utf8) { return saved }
    guard let document = PDFDocument(url: url) else { return "" }
    var parts: [String] = []
    var complete = true
    for index in 0..<document.pageCount {
        autoreleasepool {
            guard let page = document.page(at: index) else { return }
            if let text = page.string, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                parts.append(text)
            } else if let text = readText(page.thumbnail(of: CGSize(width: 2000, height: 2800), for: .mediaBox)) {
                parts.append(text)
            } else {
                complete = false
            }
        }
    }
    let result = parts.joined(separator: "\n")
    if complete { try? result.write(to: cache, atomically: true, encoding: .utf8) }
    return result
}

/// Пересобирает страницы в JPEG (~144 dpi). Возвращает сообщение для пользователя.
func compressPDF(_ url: URL, to destination: URL) -> String {
    let failure = AppLanguage.text("compress.fail")
    guard let document = PDFDocument(url: url), !document.isLocked, document.pageCount > 0 else { return failure }
    var written = 0
    let renderer = UIGraphicsPDFRenderer(bounds: PDFFileBuilder.pageRect)
    do {
        try renderer.writePDF(to: destination) { context in
            for index in 0..<document.pageCount {
                autoreleasepool {
                    guard let page = document.page(at: index) else { return }
                    let box = page.bounds(for: .mediaBox)
                    guard box.width.isFinite, box.height.isFinite,
                          box.width > 0, box.height > 0 else { return }
                    let turned = page.rotation % 180 != 0
                    let size = turned ? CGSize(width: box.height, height: box.width) : box.size
                    let scale = 1684 / max(size.width, size.height, 1)
                    let image = page.thumbnail(of: CGSize(width: size.width * scale, height: size.height * scale), for: .mediaBox)
                    guard let jpeg = image.jpegData(compressionQuality: 0.55),
                          let cgImage = UIImage(data: jpeg)?.cgImage else { return }
                    PDFFileBuilder.draw(cgImage, in: context)
                    written += 1
                }
            }
        }
    } catch {
        try? FileManager.default.removeItem(at: destination)
        return failure
    }
    func bytes(_ file: URL) -> Int { (try? FileManager.default.attributesOfItem(atPath: file.path)[.size] as? Int) ?? 0 }
    let before = bytes(url), after = bytes(destination)
    guard written == document.pageCount, after > 0, after < before else {
        try? FileManager.default.removeItem(at: destination)
        return written == document.pageCount ? AppLanguage.text("compress.small") : failure
    }
    let format = { (n: Int) in ByteCountFormatter.string(fromByteCount: Int64(n), countStyle: .file) }
    return AppLanguage.format("compress.ok", format(before), format(after))
}

@MainActor
func authenticate() async -> Bool {
    let context = LAContext()
    return (try? await context.evaluatePolicy(.deviceOwnerAuthentication,
                                              localizedReason: AppLanguage.text("auth.reason"))) ?? false
}

/// Замок: при уходе в фон экран с документами убирается до проверки.
struct AppSettingsSheet: View {
    @Binding var selection: String
    @AppStorage("searchablePDFOnSave") private var searchablePDFOnSave = true
    @AppStorage("autoNameScans") private var autoNameScans = false
    @AppStorage("splitBookSpread") private var splitBookSpread = false
    @Environment(\.dismiss) private var dismiss

    private let choices: [(String, String)] = [
        ("system", "🌐  " + AppLanguage.text("system.language")),
        ("ru", "🇷🇺  Русский"), ("en", "🇬🇧  English"), ("es", "🇪🇸  Español"),
        ("fr", "🇫🇷  Français"), ("de", "🇩🇪  Deutsch"), ("it", "🇮🇹  Italiano"),
        ("pt", "🇵🇹  Português"), ("zh-Hans", "🇨🇳  中文（简体）"),
        ("ja", "🇯🇵  日本語"), ("ar", "🇸🇦  العربية")
    ]

    var body: some View {
        NavigationStack {
            Form {
                Section("PDF") {
                    Toggle(AppLanguage.text("text.layer"), isOn: $searchablePDFOnSave)
                    Toggle(AppLanguage.text("library.auto.name"), isOn: $autoNameScans)
                        .disabled(!searchablePDFOnSave)
                    Text(AppLanguage.text("library.auto.name.note"))
                        .font(.footnote).foregroundStyle(.secondary)
                }
                Section(AppLanguage.text("book")) {
                    Toggle(AppLanguage.text("book.spread"), isOn: $splitBookSpread)
                    Text(AppLanguage.text("book.spread.note"))
                        .font(.footnote).foregroundStyle(.secondary)
                }
                Section("NPS 2.1") {
                    let base = "https://github.com/Haker112233/SCANER_-/blob/release/nps-2.1/"
                    if let privacy = URL(string: base + "PRIVACY.md"), let support = URL(string: base + "SUPPORT.md") {
                        Link(AppLanguage.text("privacy.link"), destination: privacy)
                        Link(AppLanguage.text("support.link"), destination: support)
                    }
                }
                Section(AppLanguage.text("language")) {
                    ForEach(choices, id: \.0) { code, title in
                        Button {
                            selection = code
                            dismiss()
                        } label: {
                            HStack {
                                Text(title).foregroundStyle(.primary)
                                Spacer()
                                if selection == code {
                                    Image(systemName: "checkmark").foregroundStyle(.cyan)
                                }
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(selection == code ? .isSelected : [])
                    }
                }
                Section {
                    Text(AppLanguage.text("language.note"))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle(AppLanguage.text("settings"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(AppLanguage.text("done")) { dismiss() }
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}

struct RootView: View {
    @AppStorage("appLanguage") private var language = "ru"

    var body: some View {
        LockGate()
            .environment(\.layoutDirection, AppLanguage.current == "ar" ? .rightToLeft : .leftToRight)
            .environment(\.locale, Locale(identifier: language == "system" ? AppLanguage.current : language))
            .tint(StudioStyle.accent)
    }
}

struct LockGate: View {
    @AppStorage("lock") private var lock = false
    @State private var unlocked = false
    @Environment(\.scenePhase) private var phase

    var body: some View {
        Group {
            if !lock || unlocked {
                HomeView().onAppear { if !lock { unlocked = true } }
            } else {
                VStack(spacing: 20) {
                    Image(systemName: "lock.fill").font(.largeTitle)
                    Button(AppLanguage.text("lock.unlock"), action: unlock).buttonStyle(.borderedProminent).foregroundStyle(.white)
                }
                .onAppear(perform: unlock)
            }
        }
        .onChange(of: phase) { _, value in
            if value == .background && lock { unlocked = false }
        }
    }

    func unlock() {
        Task { @MainActor in
            if await authenticate() { unlocked = true }
        }
    }
}

struct MergeQueue: Identifiable {
    let id = UUID()
    let urls: [URL]
}

struct MergeOrder: View {
    @State var urls: [URL]
    let merge: ([URL]) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                ForEach(urls, id: \.self) { Text($0.lastPathComponent) }
                    .onMove { urls.move(fromOffsets: $0, toOffset: $1) }
            }
            .environment(\.editMode, .constant(.active))
            .navigationTitle(AppLanguage.text("file.order"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(AppLanguage.text("cancel")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(AppLanguage.text("merge.action")) {
                        merge(urls)
                        dismiss()
                    }
                }
            }
        }
    }
}

struct PageOrganizer: View {
    @State private var pages: [PDFPage]
    let apply: ([PDFPage]) -> Void
    @Environment(\.dismiss) private var dismiss

    init(document: PDFDocument, apply: @escaping ([PDFPage]) -> Void) {
        _pages = State(initialValue: (0..<document.pageCount).compactMap { document.page(at: $0) })
        self.apply = apply
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(Array(pages.enumerated()), id: \.offset) { index, page in
                    HStack(spacing: 14) {
                        PageThumbnail(page: page, rotation: page.rotation)
                            .frame(width: 48, height: 64)
                        Text(AppLanguage.format("page.number", index + 1))
                            .font(.body.weight(.medium))
                        Spacer()
                        Image(systemName: "line.3.horizontal")
                            .foregroundStyle(.secondary)
                    }
                    .listRowBackground(Color.clear)
                }
                .onMove { pages.move(fromOffsets: $0, toOffset: $1) }
            }
            .environment(\.editMode, .constant(.active))
            .scrollContentBackground(.hidden)
            .background(Color(uiColor: .systemBackground))
            .navigationTitle(AppLanguage.text("page.order"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(AppLanguage.text("cancel")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(AppLanguage.text("done")) {
                        apply(pages)
                        dismiss()
                    }
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}

struct SignaturePad: View {
    let apply: (UIImage, CGFloat) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var strokes: [[CGPoint]] = []
    @State private var drawing = false
    @State private var position: CGFloat = 1

    var path: Path {
        var path = Path()
        for stroke in strokes {
            path.addLines(stroke)
        }
        return path
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                path.stroke(Color.black, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
                    .frame(width: 320, height: 160)
                    .background(Color.white)
                    .contentShape(Rectangle())
                    .clipped()
                    .gesture(DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            if !drawing {
                                strokes.append([])
                                drawing = true
                            }
                            strokes[strokes.count - 1].append(value.location)
                        }
                        .onEnded { _ in drawing = false })
                Picker(AppLanguage.text("signature.position"), selection: $position) {
                    Text(AppLanguage.text("left")).tag(CGFloat(0))
                    Text(AppLanguage.text("center")).tag(CGFloat(0.5))
                    Text(AppLanguage.text("right")).tag(CGFloat(1))
                }
                .pickerStyle(.segmented)
                Button(AppLanguage.text("signature.clear")) { strokes = [] }
                Spacer()
            }
            .padding()
            .navigationTitle(AppLanguage.text("signature.title"))
            .navigationBarTitleDisplayMode(.inline)
            .interactiveDismissDisabled()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(AppLanguage.text("cancel")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(AppLanguage.text("signature.place"), action: finish).disabled(strokes.isEmpty)
                }
            }
        }
    }

    func finish() {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 3
        format.opaque = false
        let image = UIGraphicsImageRenderer(size: CGSize(width: 320, height: 160), format: format).image { context in
            let cg = context.cgContext
            cg.addPath(path.cgPath)
            cg.setStrokeColor(UIColor.black.cgColor)
            cg.setLineWidth(3)
            cg.setLineCap(.round)
            cg.setLineJoin(.round)
            cg.strokePath()
        }
        apply(image, position)
        dismiss()
    }
}

struct EditTarget: Identifiable {
    let id = UUID()
    let source: PDFPage
    let edit: Page
    let number: Int
}

struct CropExisting: View {
    @State var page: Page
    let number: Int
    let apply: (Page) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        Editor(page: $page, count: number,
               retake: {}, next: {},
               save: {
                   apply(page)
                   dismiss()
               },
               close: { dismiss() },
               existing: true)
    }
}


struct PageThumbnail: View {
    let page: PDFPage
    let rotation: Int
    @State private var image: UIImage?

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image).resizable().aspectRatio(contentMode: .fit)
            } else {
                RoundedRectangle(cornerRadius: 4).fill(Color.gray.opacity(0.18))
                    .overlay { Image(systemName: "doc.text").foregroundStyle(.tertiary) }
            }
        }
        .frame(width: 78, height: 104)
        .task(id: rotation) {
            let target = page
            let made = await runDisposableImageWork {
                target.thumbnail(of: CGSize(width: 156, height: 208), for: .mediaBox)
            }
            guard !Task.isCancelled else { return }
            image = made
        }
    }
}

/// The same first two mode buttons are used in camera, capture editor and PDF editor.
struct ScanModeTools: View {
    @Binding var book: Bool
    var body: some View {
        HStack(spacing: 18) {
            modeButton(AppLanguage.text("document"), "doc.text", active: !book) { book = false }
            modeButton(AppLanguage.text("book"), "book", active: book) { book = true }
        }
    }
    private func modeButton(_ title: String, _ symbol: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 5) {
                Image(systemName: symbol).font(.system(size: 18, weight: .medium))
                .foregroundStyle(active ? Color.cyan : Color.primary)
                .frame(width: 44, height: 34).background(.thinMaterial, in: RoundedRectangle(cornerRadius: 12))
                Text(title).font(.caption2)
            }
            .foregroundStyle(active ? Color.cyan : Color.primary)
            .frame(minWidth: 64, minHeight: 44)
            .background(active ? Color.cyan.opacity(0.12) : Color.clear, in: RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(active ? .isSelected : [])
    }
}

struct DraftThumbnail: View {
    let url: URL
    @State private var image: UIImage?
    var body: some View {
        Group {
            if let image { Image(uiImage: image).resizable().scaledToFit() }
            else { RoundedRectangle(cornerRadius: 4).fill(.gray.opacity(0.2)).overlay { Image(systemName: "doc") } }
        }
        .task(id: url) {
            let target = url
            guard let thumbnail = await runDisposableImageWork({ draftThumbnail(at: target) }),
                  !Task.isCancelled else { return }
            image = thumbnail
        }
    }
}

struct SearchablePDFResult {
    let data: Data
    let text: String
    let errors: Int
    let changed: Bool
}

/// Never called on the scan/save path. Works on an isolated PDF snapshot off the main thread.
enum PDFTextLayerBuilder {
    static func build(_ data: Data) -> SearchablePDFResult? {
        guard let source = PDFDocument(data: data), source.pageCount > 0 else { return nil }
        let expectedPages = source.pageCount
        let output = source // isolated snapshot: retain document attributes and unaffected pages
        var retained: [PDFDocument] = [source]
        var text: [String] = []
        var errors = 0
        var changed = false
        for index in 0..<expectedPages {
            let ok: Bool = autoreleasepool {
                guard let page = source.page(at: index) else { return false }
                let existing = (page.string ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                if !existing.isEmpty {
                    text.append(existing)
                    return true
                }
                // Preserve annotations/ink rather than flatten or misplace them during OCR.
                guard page.annotations.isEmpty, let reference = page.pageRef else {
                    errors += 1; return true
                }
                let raw = page.bounds(for: .mediaBox)
                let turned = abs(page.rotation) % 180 != 0
                let size = turned ? CGSize(width: raw.height, height: raw.width) : raw.size
                guard size.width > 0, size.height > 0 else { return false }
                let bounds = CGRect(origin: .zero, size: size)
                let scale = min(CGFloat(4), 4200 / max(size.width, size.height))
                guard let image = page.thumbnail(of: CGSize(width: size.width * scale, height: size.height * scale), for: .mediaBox).cgImage else {
                    errors += 1; return true
                }
                var recognized: String?
                let result = UIGraphicsPDFRenderer(bounds: bounds).pdfData { context in
                    context.beginPage()
                    let graphics = context.cgContext
                    // Draw original PDF content, not the OCR thumbnail. Keep source resolution/vector content.
                    graphics.saveGState()
                    graphics.translateBy(x: 0, y: bounds.height)
                    graphics.scaleBy(x: 1, y: -1)
                    let transform = reference.getDrawingTransform(.mediaBox, rect: bounds, rotate: 0, preserveAspectRatio: true)
                    graphics.concatenate(transform)
                    graphics.drawPDFPage(reference)
                    graphics.restoreGState()
                    recognized = PDFFileBuilder.addTextLayer(image, in: bounds, context: graphics)
                }
                guard let recognized else {
                    errors += 1; return true
                }
                guard !recognized.isEmpty else {
                    return true
                }
                guard let made = PDFDocument(data: result), let madePage = made.page(at: 0) else { return false }
                retained.append(made)
                output.removePage(at: index)
                output.insert(madePage, at: index)
                text.append(recognized)
                changed = true
                return true
            }
            if !ok { return nil }
        }
        guard output.pageCount == expectedPages else { return nil }
        let encoded: Data? = changed ? withExtendedLifetime(retained, { output.dataRepresentation() }) : data
        guard let result = encoded else { return nil }
        return SearchablePDFResult(data: result, text: text.joined(separator: "\n\n"), errors: errors, changed: changed)
    }
}


/// Persist editing parameters separately from the rendered thumbnail/PDF source.
/// Only the active full-resolution image is held in memory while browsing pages.
private struct DraftPageEdit: Codable, Equatable {
    let quad: [CGPoint]
    let turns: Int
    let zoom: Double
    let curved: Bool
    let sharpen: Bool
    let bends: [CGPoint]
    let filter: Int
    let rectangularCrop: Bool?
    let highQuality: Bool?
    let flattenLines: Bool?
    let whitening: Double?
    let brightness: Double?
    let contrast: Double?
    let cleanupStrokes: [CleanupStroke]?
    init(_ page: Page) {
        quad = page.quad; turns = page.turns; zoom = Double(page.zoom)
        curved = page.curved; sharpen = page.sharpen; bends = page.bends; filter = page.filter.rawValue
        rectangularCrop = page.rectangularCrop
        highQuality = page.highQuality
        flattenLines = page.flattenLines
        whitening = page.whitening
        brightness = page.brightness
        contrast = page.contrast
        cleanupStrokes = page.cleanupStrokes
    }
    func apply(to image: UIImage) -> Page? {
        guard quad.count == 4, bends.count == 4, zoom.isFinite,
              (quad + bends).allSatisfy({ $0.x.isFinite && $0.y.isFinite }),
              let filter = ScanFilter(rawValue: filter) else { return nil }
        var page = Page(existing: image)
        page.quad = quad; page.turns = turns; page.zoom = CGFloat(zoom)
        page.curved = curved; page.sharpen = sharpen; page.bends = bends; page.filter = filter
        page.rectangularCrop = rectangularCrop ?? false
        page.highQuality = highQuality ?? false
        page.flattenLines = flattenLines ?? false
        page.whitening = min(1, max(0, whitening ?? 0.84))
        let b = brightness ?? 0, k = contrast ?? 1
        page.brightness = b.isFinite ? min(0.25, max(-0.25, b)) : 0
        page.contrast = k.isFinite ? min(1.5, max(0.7, k)) : 1
        page.cleanupStrokes = (cleanupStrokes ?? []).filter { stroke in
            stroke.width.isFinite && (0.006...0.10).contains(stroke.width) &&
            stroke.points.allSatisfy { $0.x.isFinite && $0.y.isFinite && (0...1).contains($0.x) && (0...1).contains($0.y) }
        }
        return page
    }
}

private enum DraftPageStore {
    private static func source(_ url: URL) -> URL {
        draftDir.appendingPathComponent("edit-source", isDirectory: true).appendingPathComponent(url.lastPathComponent)
    }
    private static func metadata(_ url: URL) -> URL { source(url).appendingPathExtension("json") }

    static func load(_ url: URL, defaultBook: Bool) -> Page? {
        if let data = try? Data(contentsOf: metadata(url)),
           let state = try? JSONDecoder().decode(DraftPageEdit.self, from: data),
           let original = UIImage(contentsOfFile: source(url).path),
           let page = state.apply(to: original) { return page }
        guard let image = UIImage(contentsOfFile: url.path) else { return nil }
        var page = Page(existing: image)
        page.curved = defaultBook
        return page
    }

    static func save(_ page: Page, to url: URL, replacingOriginal: Bool = false) -> Bool {
        defer { ciContext.clearCaches() }
        do {
            let next = DraftPageEdit(page)
            if !replacingOriginal, FileManager.default.fileExists(atPath: url.path),
               FileManager.default.fileExists(atPath: source(url).path),
               let data = try? Data(contentsOf: metadata(url)),
               let existing = try? JSONDecoder().decode(DraftPageEdit.self, from: data), existing == next {
                return true // Simply viewing/switching an unchanged page never recompresses it.
            }
            try FileManager.default.createDirectory(at: source(url).deletingLastPathComponent(), withIntermediateDirectories: true)
            if replacingOriginal || !FileManager.default.fileExists(atPath: source(url).path) {
                guard let original = page.image.jpegData(compressionQuality: page.highQuality ? 1 : 0.98) else { return false }
                try original.write(to: source(url), options: .atomic)
            }
            guard let rendered = page.render().jpegData(compressionQuality: page.highQuality ? 0.99 : 0.95) else { return false }
            let data = try JSONEncoder().encode(next)
            try rendered.write(to: url, options: .atomic)
            try data.write(to: metadata(url), options: .atomic)
            return true
        } catch { return false }
    }

    static func duplicate(_ url: URL, to target: URL) throws {
        do {
            try FileManager.default.copyItem(at: url, to: target)
            if FileManager.default.fileExists(atPath: source(url).path) {
                try FileManager.default.copyItem(at: source(url), to: source(target))
            }
            if FileManager.default.fileExists(atPath: metadata(url).path) {
                try FileManager.default.copyItem(at: metadata(url), to: metadata(target))
            }
        } catch {
            try? FileManager.default.removeItem(at: target)
            removeSidecars(target)
            throw error
        }
    }

    static func removeSidecars(_ url: URL) {
        try? FileManager.default.removeItem(at: source(url))
        try? FileManager.default.removeItem(at: metadata(url))
    }
}


private enum ScanCaptureMode: Int, CaseIterable {
    case document, book, highQuality, receipt, card, idCard, board
    var title: String {
        switch self {
        case .document: return AppLanguage.text("document")
        case .book: return AppLanguage.text("book")
        case .highQuality: return AppLanguage.text("scan.hq")
        case .receipt: return AppLanguage.text("scan.receipt")
        case .card: return AppLanguage.text("scan.card")
        case .idCard: return AppLanguage.text("scan.id")
        case .board: return AppLanguage.text("scan.board")
        }
    }
    var symbol: String {
        switch self {
        case .document: return "doc.text"
        case .book: return "book"
        case .highQuality: return "sparkles"
        case .receipt: return "receipt"
        case .card: return "person.text.rectangle"
        case .idCard: return "person.crop.rectangle"
        case .board: return "rectangle.and.pencil.and.ellipsis"
        }
    }
    var shortTitle: String { self == .highQuality ? "HQ" : title }
}

/// Camera-style arc. Drag the scale sideways or tap an option; no standard menu sheet.
private struct ScanModeDial: View {
    @Binding var selection: ScanCaptureMode
    var heldRotation: CGFloat? = nil
    let close: () -> Void
    @State private var dragOrigin: CGFloat?
    @State private var dragMode = 0
    @State private var dialRotation: CGFloat?
    private var angle: CGFloat { heldRotation ?? dialRotation ?? (-CGFloat(selection.rawValue - 1) * 35) }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(selection.title).font(.subheadline.weight(.semibold)).lineLimit(2)
                Spacer()
                Button(action: close) { Image(systemName: "checkmark.circle.fill").font(.title2) }
                    .accessibilityLabel(AppLanguage.text("done"))
            }.padding(.horizontal, 18).padding(.top, 12)
            GeometryReader { geometry in
                let radius = geometry.size.width * 0.62
                let center = CGPoint(x: geometry.size.width / 2, y: radius + 18)
                ZStack(alignment: .topLeading) {
                    DialTicks(rotation: angle)
                        .stroke(Color.white.opacity(0.65), lineWidth: 1)
                        .allowsHitTesting(false)
                    Image(systemName: "triangle.fill")
                        .font(.system(size: 11)).rotationEffect(.degrees(180))
                        .foregroundStyle(.yellow)
                        .position(x: geometry.size.width / 2, y: 8)
                    ForEach(ScanCaptureMode.allCases, id: \.rawValue) { mode in
                        let radians = (-125 + CGFloat(mode.rawValue) * 35 + angle) * .pi / 180
                        let labelRadius = radius - 40
                        Button {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) { selection = mode }
                            UISelectionFeedbackGenerator().selectionChanged()
                            close()
                        } label: {
                            VStack(spacing: 4) {
                                Image(systemName: mode.symbol).font(.title3)
                                Text(mode.shortTitle).font(.caption.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7)
                            }
                            .foregroundStyle(mode == selection ? Color.yellow : Color.white)
                            .frame(width: 104, height: 54)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(mode.title)
                        .accessibilityAddTraits(mode == selection ? .isSelected : [])
                        .position(x: center.x + cos(radians) * labelRadius,
                                  y: center.y + sin(radians) * labelRadius)
                    }
                }
                .contentShape(Rectangle())
                .simultaneousGesture(DragGesture(minimumDistance: 12)
                    .onChanged { value in
                        let current = atan2(value.location.y - center.y, value.location.x - center.x) * 180 / .pi
                        if dragOrigin == nil {
                            dragOrigin = atan2(value.startLocation.y - center.y, value.startLocation.x - center.x) * 180 / .pi
                            dragMode = selection.rawValue
                        }
                        var delta = current - (dragOrigin ?? current)
                        if delta > 180 { delta -= 360 }
                        if delta < -180 { delta += 360 }
                        let rotation = min(35, max(-35, -CGFloat(dragMode - 1) * 35 + delta))
                        dialRotation = rotation
                        let index = min(2, max(0, Int((1 - rotation / 35).rounded())))
                        if selection.rawValue != index {
                            selection = ScanCaptureMode(rawValue: index) ?? .document
                            UISelectionFeedbackGenerator().selectionChanged()
                        }
                    }
                    .onEnded { _ in
                        dragOrigin = nil
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) { dialRotation = nil }
                    })
            }
            Text(AppLanguage.text("scan.mode.drag")).font(.caption2).foregroundStyle(.secondary).padding(.bottom, 10)
        }
        .frame(height: 214)
        .background {
            GeometryReader { geometry in
                Circle().fill(Color.black.opacity(0.82))
                    .frame(width: geometry.size.width * 1.24, height: geometry.size.width * 1.24)
                    .position(x: geometry.size.width / 2, y: geometry.size.width * 0.62 + 58)
            }.clipped()
        }
    }
}

private struct DialTicks: Shape {
    var rotation: CGFloat
    var animatableData: CGFloat {
        get { rotation }
        set { rotation = newValue }
    }
    func path(in rect: CGRect) -> Path {
        let radius = rect.width * 0.62
        let center = CGPoint(x: rect.midX, y: radius + 18)
        var path = Path()
        for tick in 0...70 {
            let radians = (-160 + CGFloat(tick) * 2 + rotation) * .pi / 180
            let length: CGFloat = tick % 5 == 0 ? 17 : 8
            path.move(to: CGPoint(x: center.x + cos(radians) * radius, y: center.y + sin(radians) * radius))
            path.addLine(to: CGPoint(x: center.x + cos(radians) * (radius - length), y: center.y + sin(radians) * (radius - length)))
        }
        return path
    }
}
