//
//  Tool.swift
//  FolderWatchAgent
//
//  Created by Anussha on 10/07/26.
//

import Foundation

protocol Tool
{
    var name : String {get}
    var description : String {get}
    var parametersSchema : [String:Any] {get}
    func execute (arguments:[String:Any])->String
}
