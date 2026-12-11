-- @docclass
-- TibiaPremiumStateButton (data/styles/components/button.otui): the official button that shows the premium
-- state. Without premium it is the blue "Get Premium" button; with premium it is grey, checked and disabled.

UIPremiumStateButton = extends(UIButton, 'UIPremiumStateButton')

function UIPremiumStateButton:setHasPremium(hasPremium)
    self.hasPremium = hasPremium and true or false
    -- $on of the style: grey down image and the "Premium" icon
    self:setOn(self.hasPremium)
    self:setEnabled(not self.hasPremium)
end

function UIPremiumStateButton:getHasPremium()
    return self.hasPremium == true
end
