// A synthetic four-page brief used by the UI test. Draw native PDF text for search and OCR.
func seedTour() {
    let output = docs.appendingPathComponent("Атлас.pdf")
    let rect = CGRect(x: 0,y: 0,width: 600,height: 800)
    let titles = ["Маршрут","Расписание","Смета","Контакты"]
    let details = ["Выходные у озера","Программа на день","Расходы на группу","Организаторы"]
    let rows = [["Старт","Озеро","Привал","Финиш"],["Встреча","Поход","Обед","Возвращение"],["Билеты","Трансфер","Питание","Итого"],["Координатор","Гид","Фотограф","Водитель"]]
    let values = [["0 км","3 км","5 км","8 км"],["08:30","09:00","12:00","17:00"],["2 400","3 600","1 200","7 200"],["Ольга","Максим","Мария","Игорь"]]
    let palette = [0x204bdc,0x08776c,0xc45628,0x7439bf]
    func color(_ rgb: Int) -> UIColor {
        UIColor(red: CGFloat((rgb >> 16)&255)/255,green: CGFloat((rgb >> 8)&255)/255,blue: CGFloat(rgb&255)/255,alpha: 1)
    }
    func label(_ text:String,_ x:CGFloat,_ y:CGFloat,_ size:CGFloat,_ ink:UIColor,_ bold:Bool=false) {
        (text as NSString).draw(at:CGPoint(x:x,y:y),withAttributes:[.font:UIFont.systemFont(ofSize:size,weight:bold ? .bold : .regular),.foregroundColor:ink])
    }
    try? UIGraphicsPDFRenderer(bounds:rect).writePDF(to:output) { context in
        for i in 0..<4 {
            context.beginPage()
            let accent = color(palette[i])
            accent.setFill()
            context.fill(CGRect(x:0,y:0,width:600,height:270))
            label("АТЛАС    /    ПУТЕВОДИТЕЛЬ",36,35,18,.white,true)
            label("0\(i+1)",433,25,105,UIColor.white.withAlphaComponent(0.35),true)
            label(titles[i],36,128,58,.white,true)
            label(details[i],38,208,27,.white)
            for j in 0..<4 {
                let y = CGFloat(312+j*93)
                color(0xe8ecf1).setFill()
                context.fill(CGRect(x:36,y:y+72,width:528,height:2))
                label(rows[i][j],38,y+12,29,color(0x17213e),true)
                label(values[i][j],406,y+12,27,accent,true)
            }
            label("ПЛАН ПОЕЗДКИ    /    2026",36,730,18,accent,true)
            label("\(i+1)   /   4",490,730,18,accent,true)
        }
    }
}
