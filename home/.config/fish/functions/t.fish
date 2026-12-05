function t
    set -l text "$argv"
    if string match -qr '[а-яА-ЯёЁ]' -- "$text"
        # Текст русский → переводим на английский
        QT_LOGGING_RULES="*.debug=false" crow -b -s ru -t en "$text" 2>/dev/null
    else
        # Текст не русский → переводим на русский
        QT_LOGGING_RULES="*.debug=false" crow -b -t ru "$text" 2>/dev/null
    end
end
